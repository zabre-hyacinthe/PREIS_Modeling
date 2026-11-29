#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""PREIS-Modeling : SURVEILLANCE AUTOMATIQUE des epidemies declarees en Afrique (source : OMS, Disease Outbreak News, API publique).
Toutes les 3 heures (workflow preis_event_watch.yml) : lit les derniers DON, repere ceux qui concernent un pays africain et une maladie connue du registre,
cree l'evenement (maladie x pays) dans data/events/events.csv et laisse event_alerts.py envoyer le "kit de reponse".
Regles :
  - 1re execution = BASELINE : les DON deja publies sont marques "vus", aucun evenement n'est cree (pas d'inondation d'alertes).
  - un DON deja vu n'est jamais retraite ; un DON qui suit une epidemie deja ouverte (meme maladie, meme pays) ne cree rien ; un nouveau pays touche cree un nouvel evenement.
  - un DON annoncant la FIN de l'epidemie ferme l'evenement (active = no).
  - validation : PREIS_EVENTS_AUTOVALIDATE=true -> validated_by = "AUTO:WHO-DON" (declaration officielle, verification = confirmed) ; sinon l'evenement reste EN ATTENTE
    (aucun envoi) jusqu'a ce qu'un humain renseigne validated_by. L'envoi reel depend ensuite de PREIS_EVENTS_LIVE (voir event_alerts.py).
  - panne de la source : avertissement ; echec du job si aucune lecture reussie depuis 48 h (GitHub previent alors le proprietaire du depot).
Limite : l'OMS ne publie un DON qu'apres notification RSI et evaluation (delai possible) ; les declarations propres a Africa CDC (ex. urgence continentale) ne sont pas dans cette source."""
import argparse, csv, datetime as dt, json, os, re, sys, time, urllib.request
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import event_alerts as A

root = A.root
SEEN = os.path.join(root, "data", "events", "seen_don.csv")
STATUS = os.path.join(root, "data", "events", "watch_status.json")
API = "https://www.who.int/api/news/diseaseoutbreaknews?sf_culture=en&$orderby=PublicationDateAndTime%20desc&$top={top}&$select=Title,PublicationDateAndTime,UrlName,DonId,Summary"
DON_URL = "https://www.who.int/emergencies/disease-outbreak-news/item/{u}"
COLS = ["event_id", "event_date", "pathogen", "label", "species_terms", "country", "at_risk_countries", "verification", "active", "validated_by", "source", "source_url", "note"]

PATHOGENS = [  # (expression reguliere sur le titre, etiquette du registre) - le premier qui correspond l'emporte
    (r"ebola|bundibugyo|sudan virus|marburg|filovir", "Ebola / filovirus"), (r"mpox|monkeypox", "Mpox"), (r"cholera|choléra", "Choléra"), (r"measles|rougeole", "Rougeole"),
    (r"polio|poliomyelitis|\bAFP\b", "Polio"), (r"yellow fever", "Fièvre jaune"), (r"lassa", "Lassa"), (r"rift valley", "Fièvre de la vallée du Rift"),
    (r"crimean|CCHF", "Fièvre CCHF"), (r"mening", "Méningite"), (r"\bplague\b", "Peste"), (r"anthrax", "Anthrax"), (r"influenza|avian flu|H5N1|H7N9", "Grippe"),
    (r"dengue", "Dengue"), (r"rabies", "Rage"), (r"chikungunya", "Chikungunya"), (r"zika", "Zika"), (r"typhoid", "Typhoïde"), (r"diphtheria", "Diphtérie"),
    (r"pertussis|whooping", "Coqueluche"), (r"covid|sars-cov-2", "COVID-19"), (r"hepatitis", "Hépatites"), (r"malaria", "Paludisme"), (r"\bRSV\b|respiratory syncytial", "VRS"),
]
SPECIES = [(r"bundibugyo", "bundibugyo|BDBV"), (r"sudan virus|sudan ebolavirus|SUDV", "sudan virus|sudan ebolavirus|SUDV"), (r"marburg", "marburg"), (r"clade i", "clade I")]
ALIAS = {"democratic republic of the congo": "DR Congo", "drc": "DR Congo", "congo": "Republic of the Congo", "united republic of tanzania": "Tanzania", "tanzania, united republic of": "Tanzania",
         "cote d'ivoire": "Côte d’Ivoire", "côte d'ivoire": "Côte d’Ivoire", "côte d’ivoire": "Côte d’Ivoire", "cabo verde": "Cabo Verde", "cape verde": "Cabo Verde", "swaziland": "Eswatini",
         "kingdom of eswatini": "Eswatini", "sao tome and principe": "Sao Tome and Principe", "gambia (the)": "Gambia", "the gambia": "Gambia"}
END_RX = re.compile(r"declared (the )?(end|over)|(outbreak|event|epidemic) (is|was|has been) (now )?(declared )?(over|ended)|end of the (outbreak|epidemic)|declared the end", re.I)


def split_title(title):
    """'Maladie - Pays1, Pays2 and Pays3' -> (maladie, [pays]). Separateur = dernier tiret entoure d'au moins un espace apres."""
    t = (title or "").strip()
    parts = re.split(r"\s*[-–—]\s+", t)
    if len(parts) < 2: return t, []
    disease, place = " - ".join(parts[:-1]), parts[-1]
    place = re.sub(r"S[a\u00e3]o Tom[e\u00e9] and Pr[i\u00ed]ncipe", "Sao Tome_AND_Principe", place)       # ne pas couper ce nom compose
    names = [x.strip().replace("_AND_", " and ") for x in re.split(r",|\band\b|&|;", place) if x.strip()]
    return disease.strip(), names


def norm_country(name, known):
    k = name.strip().strip(".").lower()
    k = re.sub(r"^the ", "", k)
    if k in ALIAS: return ALIAS[k]
    for c in known:
        if c.lower() == k: return c
    return None


def map_pathogen(title):
    for rx, lab in PATHOGENS:
        if re.search(rx, title, re.I): return lab
    return ""


def species_terms(title):
    for rx, terms in SPECIES:
        if re.search(rx, title, re.I): return terms
    return ""


def make_id(d, pathogen, country, existing):
    code = re.sub(r"[^A-Za-z]", "", pathogen)[:3].upper() + "-" + re.sub(r"[^A-Za-z]", "", country)[:3].upper()
    eid = "EVT-%s-%s" % (d.strftime("%Y-%m"), code); k = 2; base = eid
    while eid in existing: eid = "%s-%d" % (base, k); k += 1
    return eid


def process(items, E, seen_ids, known, today, autovalidate):
    """Retourne (nouvelles lignes, evenements a fermer, lignes 'vu')."""
    new, close, seen_rows = [], [], []
    ids = set(E.event_id)
    open_keys = {(r.pathogen, r.country) for r in E.itertuples() if str(r.active).lower() == "yes"}
    for it in sorted(items, key=lambda x: x.get("PublicationDateAndTime") or ""):
        did = it.get("DonId") or it.get("UrlName")
        if not did or did in seen_ids: continue
        title = (it.get("Title") or "").strip(); summ = it.get("Summary") or ""
        pub = (it.get("PublicationDateAndTime") or "")[:10] or today
        disease, names = split_title(title)
        countries = [c for c in (norm_country(n, known) for n in names) if c]
        path = map_pathogen(title)
        act = []
        if not countries: act.append("hors Afrique ou pays non reconnu")
        elif not path: act.append("maladie non reconnue : a classer a la main")
        else:
            for c in countries:
                key = (path, c)
                if END_RX.search(summ):
                    if key in open_keys: close.append(key); open_keys.discard(key); act.append("fin d'epidemie : %s/%s" % key)
                    continue
                if key in open_keys: act.append("epidemie deja ouverte : %s/%s" % key); continue
                d = dt.date.fromisoformat(pub)
                eid = make_id(d, path, c, ids); ids.add(eid); open_keys.add(key)
                new.append(dict(event_id=eid, event_date=pub, pathogen=path, label=disease, species_terms=species_terms(title), country=c, at_risk_countries="",
                                verification="confirmed", active="yes", validated_by="AUTO:WHO-DON" if autovalidate else "", source="WHO Disease Outbreak News " + did,
                                source_url=DON_URL.format(u=it.get("UrlName") or did),
                                note="Detecte automatiquement le %s ; date = publication du DON (la declaration nationale peut etre anterieure)." % today))
                act.append("EVENEMENT cree : %s" % eid)
        seen_rows.append(dict(don_id=did, published=pub, title=title, first_seen=today, action=" | ".join(act) or "aucune action"))
    return new, close, seen_rows


def fetch(top=50, tries=3):
    last = None
    for k in range(tries):
        try:
            req = urllib.request.Request(API.format(top=top), headers={"User-Agent": "PREIS-Modeling-event-watch/1.0 (Africa CDC research prototype)", "Accept": "application/json"})
            with urllib.request.urlopen(req, timeout=40) as r: return json.loads(r.read().decode("utf-8"))["value"]
        except Exception as e:
            last = e; time.sleep(3 * (k + 1))
    raise last


def write_status(ok, msg, n=0):
    st = json.load(open(STATUS)) if os.path.exists(STATUS) else {}
    now = dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds")
    st.update(last_attempt=now, last_message=msg[:300], items_read=n)
    if ok: st["last_success"] = now
    os.makedirs(os.path.dirname(STATUS), exist_ok=True); json.dump(st, open(STATUS, "w"), indent=1)
    return st


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--offline", help="fichier JSON (reponse de l'API) au lieu d'appeler l'OMS : tests")
    ap.add_argument("--top", type=int, default=50); ap.add_argument("--autovalidate", action="store_true")
    a = ap.parse_args()
    autoval = a.autovalidate or os.environ.get("PREIS_EVENTS_AUTOVALIDATE", "false").lower() == "true"
    today = dt.date.today().isoformat()
    try:
        items = json.load(open(a.offline, encoding="utf-8"))["value"] if a.offline else fetch(a.top)
    except Exception as e:
        st = write_status(False, "ECHEC lecture OMS : %s" % e)
        ls = st.get("last_success")
        stale = (not ls) or (dt.datetime.now(dt.timezone.utc) - dt.datetime.fromisoformat(ls)).total_seconds() > 48 * 3600
        print("::warning::lecture OMS impossible : %s" % e)
        if stale and not a.offline:
            print("Aucune lecture reussie depuis plus de 48 h (ou jamais) : echec volontaire pour alerter."); sys.exit(1)
        return
    st = write_status(True, "ok", len(items))
    E = A.load_events(); ref = A.load_ref(); known = list(ref.keys())
    if not os.path.exists(SEEN):
        pd.DataFrame([dict(don_id=i.get("DonId") or i.get("UrlName"), published=(i.get("PublicationDateAndTime") or "")[:10], title=i.get("Title", ""), first_seen=today, action="baseline")
                      for i in items]).to_csv(SEEN, index=False, encoding="utf-8")
        print("BASELINE : %d DON deja publies marques comme vus, aucun evenement cree." % len(items)); return
    S = pd.read_csv(SEEN, dtype=str, keep_default_na=False)
    new, close, rows = process(items, E, set(S.don_id), known, today, autoval)
    if rows: pd.concat([S, pd.DataFrame(rows)]).to_csv(SEEN, index=False, encoding="utf-8")
    if close:
        for pth, c in close: E.loc[(E.pathogen == pth) & (E.country == c) & (E.active.str.lower() == "yes"), "active"] = "no"
    if new: E = pd.concat([E, pd.DataFrame(new)], ignore_index=True)
    if new or close: E[COLS].to_csv(A.EVENTS, index=False, quoting=csv.QUOTE_MINIMAL, encoding="utf-8")
    print("DON lus : %d | nouveaux traites : %d | evenements crees : %d | fermes : %d | validation automatique : %s" % (len(items), len(rows), len(new), len(close), "oui" if autoval else "non (en attente)"))
    for r in rows: print("  %s | %s -> %s" % (r["don_id"], r["title"][:70], r["action"]))
    for e in new:
        if not e["validated_by"]: print("EN ATTENTE DE VALIDATION : %s (%s - %s) : renseigner validated_by, ou activer PREIS_EVENTS_AUTOVALIDATE" % (e["event_id"], e["pathogen"], e["country"]))


if __name__ == "__main__":
    main()
