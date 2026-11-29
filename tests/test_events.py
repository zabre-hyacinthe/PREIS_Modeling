import contextlib, io, os, sys, tempfile
import pandas as pd
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tracker"))
import event_alerts as A
import send_alerts as S

# ---- donnees SYNTHETIQUES (aucune vraie publication) -----------------------------------------------------------------------------------------------------
ref = {"Uganda": "Eastern", "Kenya": "Eastern", "Rwanda": "Eastern", "Nigeria": "Western", "DR Congo": "Central"}
def row(i, d, path, ctry, tier, cls="Compartimental / mécaniste", scope="national", title=None):
    return dict(review_status="retenu (règles, non validé humain)", title=title or ("Etude %s" % i), pathogen_v2=path, countries_name=ctry, geo_scope_v2=scope, model_class_v2=cls,
                evidence_tier=tier, first_pub_date=d, pub_year=d[:4], url="https://x.invalid/%s" % i, doi=str(i))
rows = [
 row(1, "2020-01-01", "Ebola / filovirus", "Uganda", "T3"),
 row(2, "2023-06-01", "Ebola / filovirus", "Uganda", "T2", "Séries temporelles / prévision", title="Forecast of Sudan virus in Uganda"),
 row(3, "2021-01-01", "Ebola / filovirus", "Kenya", "T4"),
 row(4, "2019-01-01", "Ebola / filovirus", "Nigeria", "T3"),
 row(5, "2022-01-01", "Ebola / filovirus", "", "T2", scope="régional/continental"),
 row(6, "2025-03-01", "Ebola / filovirus", "Uganda", "T4", "Séries temporelles / prévision", title="Sudan virus forecast after the event"),   # POSTERIEURE a l'evenement
 row(7, "2021-01-01", "Ebola / filovirus", "Uganda", "T0"),                                                                          # hors modelisation
 row(8, "2021-01-01", "Mpox", "Uganda", "T3"),                                                                                        # autre maladie
 row(9, "2021-01-01", "Ebola / filovirus", "Nigeria; Ghana; Kenya; Mali", "T3"),
]
R = pd.DataFrame(rows)
R["date"] = pd.to_datetime(R.first_pub_date); R["cs"] = R.countries_name.apply(A._list)
R = R[R.evidence_tier.map(A.TIER_PTS).fillna(0) >= A.TIER_PTS["T2"]]
ev = dict(event_id="T1", event_date="2024-06-01", pathogen="Ebola / filovirus", label="Sudan virus disease", species_terms="sudan virus", country="Uganda", at_risk_countries="",
          verification="confirmed", source="t", source_url="https://x.invalid")

K = A.kit(R, ev, ref, ev["event_date"])
ids = set(K["all"].doi)
assert "6" not in ids                                   # pas de fuite du futur
assert "7" not in ids and "8" not in ids                # T0 exclu ; autre maladie exclue
assert ids == {"1", "2", "3", "4", "5", "9"}
assert K["top"].iloc[0].doi in ("1", "2")               # une etude du pays passe avant les analogues
lv = dict(zip(K["all"].doi, K["all"].level))
assert lv["1"] == 1 and lv["3"] == 2 and lv["4"] == 4 and lv["5"] == 3 and lv["9"] == 3   # niveaux geographiques (Kenya = meme RCC ; 4 pays = multi-pays)
assert K["stats"]["n_species"] == 1 and "stale" not in K["gaps"] and "no_species" not in K["gaps"]
K2 = A.kit(R, ev, ref, "2026-01-01"); assert "6" in set(K2["all"].doi)           # avec une date ulterieure, l'etude apparait
ev0 = dict(ev, country="Rwanda", species_terms="marburg")
K0 = A.kit(R, ev0, ref, ev["event_date"]); assert "no_country" in K0["gaps"] and "no_species" in K0["gaps"]
Kn = A.kit(R, dict(ev, pathogen="Peste"), ref, ev["event_date"]); assert Kn["stats"]["n"] == 0                          # aucune etude : message honnete, pas d'erreur

# ---- destinataires --------------------------------------------------------------------------------------------------------------------------------------
P = lambda **k: dict(S.profile(dict(email="x@y.invalid", **k)), rcc=(k.get("rcc") or "").lower())
assert A.eligible(P(audience="africa_cdc"), ev, ref) and A.eligible(P(audience="analyst"), ev, ref)
assert A.eligible(P(audience="moh", countries="Uganda"), ev, ref) and not A.eligible(P(audience="moh", countries="Kenya"), ev, ref)
assert A.eligible(P(audience="rcc", rcc="Eastern"), ev, ref) and not A.eligible(P(audience="rcc", rcc="Western"), ev, ref)
assert A.eligible(P(audience="partner"), ev, ref) and not A.eligible(P(audience="partner"), dict(ev, verification="signal"), ref)

# ---- messages EN / FR -----------------------------------------------------------------------------------------------------------------------------------
for lang in ("en", "fr"):
    subj, body, txt = A.build(ev, K, P(audience="moh", name="Dr X", language=lang), "2024-06-02", lang, "contact@exemple.invalid", A.L[lang]["aud"]["moh"])
    assert "Sudan virus disease" in subj and "Uganda" in subj and "{" not in body and "%s" not in body and "%d" not in body
    assert len(body.encode()) < 100000 and "not yet validated by humans" in body.replace("&nbsp;", " ") or "non validée par des humains" in body
    assert "x@y.invalid" not in body and "x@y.invalid" not in txt
    assert subj.count("[") == 1
sj, bd, tx = A.build(ev, Kn, P(audience="moh", language="en"), "2024-06-02", "en"); assert "no modelling study" in sj
sj, bd, tx = A.build(ev, K0, P(audience="moh", language="fr"), "2024-06-02", "fr"); assert "Aucune étude spécifique" in bd

# ---- garde-fou : un evenement actif NON valide ne part jamais ----------------------------------------------------------------------------------------------
with tempfile.TemporaryDirectory() as d:
    f = os.path.join(d, "events.csv")
    E = pd.DataFrame([dict(ev, active="yes", validated_by="")]); E.to_csv(f, index=False)
    A.EVENTS, A.OUT = f, d
    os.environ["PREIS_DRY_RUN"] = "false"; os.environ["PREIS_EVENTS_LIVE"] = "true"; os.environ.pop("PREIS_RECIPIENTS_PATH", None)
    A.load_register = lambda min_tier="T2": R; A.load_ref = lambda: ref
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf): A.cmd_run(None)
    out = buf.getvalue()
    assert "BLOQUE" in out and "valides par un humain : 0" in out and not any(n.endswith(".html") for n in os.listdir(d))
    E = pd.DataFrame([dict(ev, active="yes", validated_by="Dr Z")]); E.to_csv(f, index=False)
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf): A.cmd_run(None)      # valide, mais pas de destinataires -> apercu seulement
    assert "aucun email envoye" in buf.getvalue() and any(n.endswith(".html") for n in os.listdir(d))
# ---- filtre maladie du destinataire, etiquette "specifique", declaration d'evenement -------------------------------------------------------------------------
assert not A.eligible(P(audience="africa_cdc", pathogens="mpox"), ev, ref) and A.eligible(P(audience="africa_cdc", pathogens="ebola"), ev, ref)
Ks = A.kit(R, dict(ev, event_date="2025-12-31"), ref, "2025-12-31")
_, bd, _ = A.build(ev, Ks, P(audience="africa_cdc", language="en"), "2025-12-31", "en"); assert "Specific to this virus" in bd
import add_event
with tempfile.TemporaryDirectory() as d:
    f = os.path.join(d, "events.csv"); open(f, "w", encoding="utf-8").write(",".join(add_event.COLS) + "\n")
    A.EVENTS = f; A.REG = os.path.join(os.path.dirname(__file__), "..", "hub_export", "modeling_register.csv"); A.REF = os.path.join(os.path.dirname(__file__), "..", "dashboard_shiny", "data", "country_ref.csv")
    A.load_ref = lambda: dict(zip(pd.read_csv(A.REF, dtype=str).country, pd.read_csv(A.REF, dtype=str).rcc))
    def call(*args):
        sys.argv = ["add_event.py"] + list(args); buf = io.StringIO()
        try:
            with contextlib.redirect_stdout(buf): add_event.main()
            return 0, buf.getvalue()
        except SystemExit as e: return e.code, buf.getvalue()
    base = ["--pathogen", "Ebola / filovirus", "--country", "Uganda", "--date", "2025-01-30", "--source", "WHO"]
    rc, out = call(*base); assert rc == 0 and "AUCUN envoi" in out                       # sans validateur : brouillon
    rc, out = call(*base); assert rc != 0                                                 # doublon refuse
    assert call("--pathogen", "Maladie inventee", "--country", "Uganda", "--date", "2025-01-30", "--source", "x")[0] != 0
    assert call("--pathogen", "Mpox", "--country", "Atlantide", "--date", "2025-01-30", "--source", "x")[0] != 0
    assert call("--pathogen", "Mpox", "--country", "Uganda", "--date", "2099-01-01", "--source", "x")[0] != 0
    assert call("--pathogen", "Mpox", "--country", "Uganda", "--date", "2025-01-30", "--source", "x", "--species-terms", "(")[0] != 0
    rc, out = call("--pathogen", "Mpox", "--country", "Kenya", "--date", "2025-02-01", "--source", "x", "--validated-by", "Dr Z"); assert rc == 0 and "valide par : Dr Z" in out
    E2 = pd.read_csv(f, dtype=str, keep_default_na=False); assert len(E2) == 2 and E2.validated_by.tolist() == ["", "Dr Z"]
print("event alert tests ok")
