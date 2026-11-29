#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""PREIS-Modeling : declarer un evenement epidemique (humain dans la boucle).
Ajoute une ligne a data/events/events.csv. Le champ --validated-by (nom de la personne qui valide l'evenement) est ce qui AUTORISE l'envoi ;
sans lui, l'evenement reste en brouillon (apercu possible, aucun envoi). Apres ajout : git add data/events/events.csv ; git commit ; git push -> le pipeline le traite.
Exemple :
  python tracker/add_event.py --pathogen "Ebola / filovirus" --label "Ebola disease (Bundibugyo virus)" --country "DR Congo" --date 2026-05-15 \\
     --source "WHO DON" --source-url https://www.who.int/emergencies/disease-outbreak-news/item/2026-DON602 --species-terms "bundibugyo|BDBV" --validated-by "H. R. Zabre"
Maladies valides : celles du registre (colonne pathogen_v2). Pays valides : country_ref.csv (noms anglais)."""
import argparse, csv, datetime as dt, os, re, sys
import pandas as pd
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import event_alerts as A

COLS = ["event_id", "event_date", "pathogen", "label", "species_terms", "country", "at_risk_countries", "verification", "active", "validated_by", "source", "source_url", "note"]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--pathogen", required=True); ap.add_argument("--country", required=True); ap.add_argument("--date", required=True)
    ap.add_argument("--label", default=""); ap.add_argument("--species-terms", default=""); ap.add_argument("--at-risk", default="")
    ap.add_argument("--verification", default="confirmed", choices=["confirmed", "probable", "signal"])
    ap.add_argument("--source", required=True); ap.add_argument("--source-url", default=""); ap.add_argument("--note", default="")
    ap.add_argument("--validated-by", default=""); ap.add_argument("--inactive", action="store_true")
    a = ap.parse_args()
    reg = pd.read_csv(A.REG, dtype=str, keep_default_na=False, encoding="utf-8-sig"); ref = A.load_ref()
    paths = sorted(set(reg.pathogen_v2) - {""})
    if a.pathogen not in paths: sys.exit("maladie inconnue du registre : %r\nvaleurs possibles : %s" % (a.pathogen, "; ".join(paths)))
    for c in [a.country] + A._list(a.at_risk):
        if c not in ref: sys.exit("pays inconnu (noms anglais de country_ref.csv) : %r" % c)
    try: d = dt.date.fromisoformat(a.date)
    except ValueError: sys.exit("date invalide (AAAA-MM-JJ) : %r" % a.date)
    if d > dt.date.today(): sys.exit("date dans le futur : un evenement doit deja etre declare")
    if a.species_terms:
        try: re.compile(a.species_terms)
        except re.error as e: sys.exit("species-terms n'est pas une expression reguliere valide : %s" % e)
    code = re.sub(r"[^A-Za-z]", "", a.pathogen)[:3].upper() + "-" + re.sub(r"[^A-Za-z]", "", a.country)[:3].upper()
    eid = "EVT-%s-%s" % (d.strftime("%Y-%m"), code)
    E = A.load_events()
    if (E.event_id == eid).any(): sys.exit("evenement deja present : " + eid + " (modifier la ligne a la main si besoin)")
    row = dict(event_id=eid, event_date=d.isoformat(), pathogen=a.pathogen, label=a.label, species_terms=a.species_terms, country=a.country, at_risk_countries=a.at_risk,
               verification=a.verification, active="no" if a.inactive else "yes", validated_by=a.validated_by.strip(), source=a.source, source_url=a.source_url, note=a.note)
    new = pd.concat([E, pd.DataFrame([row])], ignore_index=True)[COLS]
    new.to_csv(A.EVENTS, index=False, quoting=csv.QUOTE_MINIMAL, encoding="utf-8")
    print("evenement ajoute :", eid, "| valide par :", row["validated_by"] or "(brouillon : AUCUN envoi tant que validated_by est vide)")
    if row["verification"] == "signal": print("ATTENTION : un signal non verifie n'est jamais envoye aux partenaires (seulement Africa CDC, analystes, ministeres et RCC concernes).")
    print("apercu :  python tracker/event_alerts.py --preview %s --lang fr --audience moh" % eid)
    print("ensuite :  git add data/events/events.csv ; git commit -m \"event %s\" ; git pull --rebase ; git push" % eid)


if __name__ == "__main__":
    main()
