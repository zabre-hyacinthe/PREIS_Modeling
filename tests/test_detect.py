import contextlib, io, json, os, sys, tempfile
import pandas as pd
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tracker"))
import event_alerts as A
import detect_events as D

# ---- analyse des titres (titres reels de l'API OMS, nov. 2026) -----------------------------------------------------------------------------------------
assert D.split_title("Ebola disease caused by Bundibugyo virus- Democratic Republic of the Congo, Kenya and Nigeria") == ("Ebola disease caused by Bundibugyo virus", ["Democratic Republic of the Congo", "Kenya", "Nigeria"])
assert D.split_title("Chikungunya virus disease - Switzerland")[1] == ["Switzerland"]
assert D.split_title("Middle East respiratory syndrome (MERS) – Qatar") == ("Middle East respiratory syndrome (MERS)", ["Qatar"])
assert D.split_title("Cholera - Sao Tome and Principe")[1] == ["Sao Tome and Principe"]
assert D.split_title("Guinea-Bissau")[1] == []
known = list(A.load_ref().keys())
assert [D.norm_country(x, known) for x in ["Democratic Republic of the Congo", "Kenya", "the Gambia", "United Republic of Tanzania", "Switzerland", "Côte d'Ivoire"]] == ["DR Congo", "Kenya", "Gambia", "Tanzania", None, "Côte d’Ivoire"]
assert D.map_pathogen("Circulating vaccine-derived poliovirus type 1 - Syrian Arab Republic") == "Polio" and D.map_pathogen("Nipah virus - India") == ""
assert D.species_terms("Ebola disease caused by Bundibugyo virus") == "bundibugyo|BDBV" and D.species_terms("Marburg virus disease - Tanzania") == "marburg"

# ---- cycle complet : baseline -> detection -> doublons -> nouveau pays -> fin d'epidemie -> panne ------------------------------------------------------------
def it(did, title, date, summ=""): return dict(DonId=did, UrlName=did, Title=title, PublicationDateAndTime=date + "T19:00:00Z", Summary=summ)
with tempfile.TemporaryDirectory() as d:
    A.EVENTS = os.path.join(d, "events.csv"); D.SEEN = os.path.join(d, "seen.csv"); D.STATUS = os.path.join(d, "status.json")
    open(A.EVENTS, "w", encoding="utf-8").write(",".join(D.COLS) + "\n")
    pd.DataFrame([dict(event_id="EVT-OLD", event_date="2026-05-15", pathogen="Ebola / filovirus", label="x", species_terms="", country="DR Congo", at_risk_countries="", verification="confirmed",
                       active="yes", validated_by="Dr Z", source="s", source_url="", note="")])[D.COLS].to_csv(A.EVENTS, index=False)
    day0 = [it("2026-DON630", "Ebola disease caused by Bundibugyo virus- Democratic Republic of the Congo, Kenya and Nigeria", "2026-11-20"), it("2026-DON629", "Influenza A(H5N1) - United States of America", "2026-11-24")]
    def run(items, *extra):
        f = os.path.join(d, "api.json"); json.dump(dict(value=items), open(f, "w"))
        sys.argv = ["detect_events.py", "--offline", f] + list(extra); buf = io.StringIO()
        with contextlib.redirect_stdout(buf): D.main()
        return buf.getvalue()
    out = run(day0); assert "BASELINE" in out and len(A.load_events()) == 1                                  # 1re execution : rien n'est cree
    out = run(day0); assert "evenements crees : 0" in out                                                     # rien de nouveau
    day1 = day0 + [it("2026-DON631", "Marburg virus disease - United Republic of Tanzania", "2026-11-26"), it("2026-DON632", "Poliomyelitis - Syrian Arab Republic", "2026-11-26"),
                   it("2026-DON633", "Nipah virus disease - Nigeria", "2026-11-26"), it("2026-DON634", "Cholera - Angola", "2026-11-27")]
    out = run(day1)
    E = A.load_events(); assert len(E) == 3 and "evenements crees : 2" in out                                  # Tanzanie (Marburg) + Angola (cholera) ; Syrie hors Afrique ; Nipah non reconnu
    r = E[E.country == "Tanzania"].iloc[0]
    assert r.pathogen == "Ebola / filovirus" and r.species_terms == "marburg" and r.validated_by == "" and r.active == "yes" and r.source_url.endswith("2026-DON631")   # EN ATTENTE
    assert "EN ATTENTE DE VALIDATION" in out and "maladie non reconnue" in out
    out = run(day1); assert "evenements crees : 0" in out and len(A.load_events()) == 3                        # un DON deja vu n'est jamais retraite
    day2 = day1 + [it("2026-DON635", "Marburg virus disease - United Republic of Tanzania", "2026-12-03", "Update on the situation."),
                   it("2026-DON636", "Marburg virus disease - Tanzania, Rwanda", "2026-12-05")]
    out = run(day2); E = A.load_events()
    assert len(E) == 4 and set(E.country) == {"DR Congo", "Tanzania", "Angola", "Rwanda"}                      # suite = rien ; nouveau pays = nouvel evenement
    day3 = day2 + [it("2026-DON637", "Cholera - Angola", "2026-12-20", "The Ministry of Health declared the end of the outbreak.")]
    out = run(day3); E = A.load_events(); assert E[E.country == "Angola"].iloc[0].active == "no" and "fin d'epidemie" in out   # fermeture
    out = run(day3 + [it("2026-DON638", "Yellow fever - Ghana", "2026-12-21")], "--autovalidate")
    assert A.load_events().iloc[-1].validated_by == "AUTO:WHO-DON"                                              # validation automatique, seulement si demandee
    # ---- panne de la source -------------------------------------------------------------------------------------------------------------------------
    D.fetch = lambda top=50, tries=3: (_ for _ in ()).throw(OSError("reseau"))
    sys.argv = ["detect_events.py"]; buf = io.StringIO()
    with contextlib.redirect_stdout(buf): D.main()                                                             # derniere lecture recente : avertissement seulement
    assert "lecture OMS impossible" in buf.getvalue()
    st = json.load(open(D.STATUS)); st["last_success"] = "2020-01-01T00:00:00+00:00"; json.dump(st, open(D.STATUS, "w"))
    try:
        with contextlib.redirect_stdout(io.StringIO()): D.main()
        raise AssertionError("aurait du echouer")
    except SystemExit as e: assert e.code == 1                                                                 # source muette > 48 h : le job echoue
print("detect tests ok")
