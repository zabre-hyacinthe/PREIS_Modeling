#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""PREIS-Modeling : ALERTE EVENEMENTIELLE ("kit de reponse").
Quand un evenement epidemique est declare (maladie + pays), envoie aux publics concernes (ministere du pays, RCC, Africa CDC...) ce que la
modelisation sait DEJA sur cette maladie : etudes a lire en priorite, ce qui existe, ce qui manque.
Entrees : data/events/events.csv (evenements VALIDES PAR UN HUMAIN) + hub_export/modeling_register.csv + dashboard_shiny/data/country_ref.csv.
Modes :
  --preview ID [--as-of AAAA-MM-JJ] [--lang fr|en] [--audience africa_cdc|moh|rcc|partner]   apercu HTML (simulation, aucun envoi)
  --replay                                                                                    rejoue tous les evenements a leur date (sans fuite du futur) -> rapport
  --run                                                                                       evenements actifs ET valides (validated_by renseigne) -> apercus ; envoi reel
                                                                                              seulement si PREIS_DRY_RUN=false ET PREIS_EVENTS_LIVE=true ET destinataires ET SMTP
Un envoi n'a JAMAIS lieu sans validation humaine de l'evenement. Aucune adresse n'est affichee ni stockee (journal par hash).
Destinataires : meme CSV que send_alerts.py (PREIS_RECIPIENTS_PATH) ; colonne optionnelle `rcc` (Central|Eastern|Northern|Southern|Western).
  africa_cdc, analyst : tous les evenements ; partner : evenements confirmes ; moh : si le pays (ou un pays a risque) est dans `countries` ;
  rcc : si le pays est dans `countries` OU dans le RCC indique."""
import argparse, csv, datetime as dt, html, os, re, smtplib, ssl, sys
from email.message import EmailMessage
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import send_alerts as S

root = S.root
REG = os.path.join(root, "hub_export", "modeling_register.csv")
REF = os.path.join(root, "dashboard_shiny", "data", "country_ref.csv")
EVENTS = os.path.join(root, "data", "events", "events.csv")
OUT = os.path.join(root, "data", "outputs", "alerting", "events")
ELOG = os.path.join(root, "data", "outputs", "alerting", "event_log.csv")
TIER_PTS = {"T4": 4, "T3": 3, "T2": 2, "T1": 1}
FORECAST = {"Séries temporelles / prévision", "Simulation / scénarios", "Projection de charge / tendances"}
GEO_PTS = {1: 7, 2: 4, 3: 2, 4: 1, 5: 0}   # la geographie pese plus que le type de sortie : une etude du pays prime
TOP_N = 5

L = {
 "en": dict(
  subj="[PREIS-Modeling · EVENT] %s – %s: %d modelling studies already available (%d at evidence T3+)",
  subj0="[PREIS-Modeling · EVENT] %s – %s: no modelling study in the register yet",
  title="Event response kit", hello="Dear %s,", hello0="Hello,",
  lead="An event was declared: <b>%s</b> in <b>%s</b> (%s). Here is what modelling already knows, from the PREIS-Modeling register.",
  ev="Event", dt_="Date", src="Source", ver="Verification", verv=dict(confirmed="confirmed", probable="probable", signal="unverified signal"),
  read="Read first", spec="Specific to this virus", exists="What exists", missing="What is missing", dash="Open the dashboard",
  lv={1: "this country", 2: "same region or neighbouring", 3: "continental / multi-country", 4: "other African countries (analogues)", 5: "global or unspecified"},
  tot="%d studies on this disease (evidence T2 or higher): %s.", tiers="by evidence level", t3="%d at T3 or higher",
  fc="%d forecasting, scenario or projection studies", sp="%d specific to %s", newest="Most recent: %s",
  none="No eligible study in the register for this disease.",
  gaps=dict(no_country="No modelling study specific to %s in the register.", no_local_t3="No study at evidence T3+ for %s or its region.",
            no_local_fc="No forecasting, scenario or projection study for %s or its region.", no_species="No study specific to %s.",
            stale="The most recent study dates from %s: check for newer work.", none="No major gap detected by the rules."),
  disc="<b>Read before acting.</b> This is a <b>list of publications</b>, not an assessment of the event and not a recommendation. Classification is rule-based and "
       "<b>not yet validated by humans</b>; the evidence level is read from the abstract only. Studies of other outbreaks inform but do not replace local analysis.",
  conf="Why you receive this: %s.", unsub="To change your settings, reply to this message", contactw=" or write to %s",
  aud=dict(africa_cdc="Africa CDC receives all validated events", analyst="analysts receive all validated events", partner="you are listed as a response partner: partners receive confirmed events",
           moh="your country is concerned by this event", rcc="your Regional Coordination Centre is concerned by this event")),
 "fr": dict(
  subj="[PREIS-Modeling · ÉVÉNEMENT] %s – %s : %d études de modélisation déjà disponibles (%d de preuve T3+)",
  subj0="[PREIS-Modeling · ÉVÉNEMENT] %s – %s : aucune étude de modélisation dans le registre pour l'instant",
  title="Kit de réponse à l'événement", hello="Bonjour %s,", hello0="Bonjour,",
  lead="Un événement a été déclaré : <b>%s</b> en <b>%s</b> (%s). Voici ce que la modélisation sait déjà, d'après le registre PREIS-Modeling.",
  ev="Événement", dt_="Date", src="Source", ver="Vérification", verv=dict(confirmed="confirmé", probable="probable", signal="signal non vérifié"),
  read="À lire en priorité", spec="Spécifique à ce virus", exists="Ce qui existe", missing="Ce qui manque", dash="Ouvrir le tableau de bord",
  lv={1: "ce pays", 2: "même région ou pays voisins", 3: "continental / multi-pays", 4: "autres pays africains (analogues)", 5: "mondial ou non précisé"},
  tot="%d études sur cette maladie (preuve T2 ou plus) : %s.", tiers="par niveau de preuve", t3="%d de niveau T3 ou plus",
  fc="%d études de prévision, de scénarios ou de projection", sp="%d spécifiques à %s", newest="Plus récente : %s",
  none="Aucune étude éligible dans le registre pour cette maladie.",
  gaps=dict(no_country="Aucune étude de modélisation spécifique à %s dans le registre.", no_local_t3="Aucune étude de preuve T3+ pour %s ou sa région.",
            no_local_fc="Aucune étude de prévision, de scénarios ou de projection pour %s ou sa région.", no_species="Aucune étude spécifique à %s.",
            stale="L'étude la plus récente date du %s : vérifier les travaux plus récents.", none="Aucune lacune majeure détectée par les règles."),
  disc="<b>À lire avant d'agir.</b> Ceci est une <b>liste de publications</b>, pas une évaluation de l'événement ni une recommandation. La classification est faite par règles, "
       "<b>non validée par des humains</b> ; le niveau de preuve est lu sur le résumé seulement. Les études d'autres épidémies éclairent mais ne remplacent pas l'analyse locale.",
  conf="Pourquoi vous recevez ce message : %s.", unsub="Pour modifier vos critères, répondez à ce message", contactw=" ou écrivez à %s",
  aud=dict(africa_cdc="Africa CDC reçoit tous les événements validés", analyst="les analystes reçoivent tous les événements validés", partner="vous figurez comme partenaire de la riposte : les partenaires reçoivent les événements confirmés",
           moh="votre pays est concerné par cet événement", rcc="votre Centre de coordination régional est concerné par cet événement")),
}


def _list(x):
    return [s.strip() for s in str(x or "").replace(",", ";").split(";") if s.strip()]


def load_ref():
    r = pd.read_csv(REF, dtype=str, keep_default_na=False)
    return dict(zip(r.country, r.rcc))


def load_register(min_tier="T2"):
    R = pd.read_csv(REG, dtype=str, keep_default_na=False, encoding="utf-8-sig")
    R = R[R.review_status.str.startswith("retenu")]
    R = R[R.evidence_tier.map(TIER_PTS).fillna(0) >= TIER_PTS[min_tier]].copy()
    R["date"] = pd.to_datetime(R.first_pub_date, errors="coerce")
    R["cs"] = R.countries_name.apply(_list)
    return R


def load_events(path=None):
    return pd.read_csv(path or EVENTS, dtype=str, keep_default_na=False)


def geo_level(cs, scope, ev_country, region):
    """1 pays | 2 meme region ou pays voisins | 3 continental / multi-pays | 4 autres pays africains (analogues) | 5 mondial ou non precise."""
    if ev_country in cs and len(cs) <= 3: return 1
    if ev_country in cs: return 2
    if cs and sum(c in region for c in cs) / len(cs) >= 0.5: return 2   # au moins la moitie des pays de l'etude dans la region : pas un simple pays voisin parmi d'autres
    if len(cs) >= 4 or scope == "régional/continental": return 3
    if cs: return 4
    return 5


def kit(R, ev, rccmap, as_of=None, top=TOP_N):
    """Ce que la modelisation sait d'un evenement, SANS fuite du futur : seules les etudes publiees jusqu'a `as_of` comptent."""
    as_of = pd.Timestamp(as_of or dt.date.today())
    D = R[(R.pathogen_v2 == ev["pathogen"]) & (R.date <= as_of)].copy()
    c = ev["country"]; at_risk = _list(ev.get("at_risk_countries"))
    rcc = rccmap.get(c, "")
    region = {k for k, v in rccmap.items() if rcc and v == rcc} | set(at_risk) | {c}
    terms = (ev.get("species_terms") or "").strip()
    D["level"] = [geo_level(cs, sc, c, region) for cs, sc in zip(D.cs, D.geo_scope_v2)]
    D["species"] = D.title.str.contains(terms, case=False, regex=True, na=False) if terms else False
    D["forecast"] = D.model_class_v2.isin(FORECAST)
    age_y = (as_of - D.date).dt.days / 365.25
    D["score"] = (D.evidence_tier.map(TIER_PTS).fillna(0) + D.level.map(GEO_PTS) + D.forecast.astype(int) + 3 * D.species.astype(int) + (age_y <= 3).astype(int))
    D = D.sort_values(["score", "date"], ascending=[False, False])
    pick = D.head(top).copy()
    for cond in (D.level == 1, (D.level <= 2) & D.forecast):   # garanties : au moins une etude locale, au moins une etude locale de prevision
        if cond.any() and not cond.reindex(pick.index, fill_value=False).any():
            best = D.loc[[D[cond].index[0]]]
            pick = pd.concat([pick.iloc[:-1], best]) if len(pick) >= top else pd.concat([pick, best])
    loc = D[D.level <= 2]
    st = dict(n=len(D), by_level={k: int((D.level == k).sum()) for k in range(1, 6)}, by_tier={t: int((D.evidence_tier == t).sum()) for t in ["T4", "T3", "T2"]},
              n_t3=int(D.evidence_tier.isin(["T3", "T4"]).sum()), n_forecast=int(D.forecast.sum()), n_species=int(D.species.sum()) if terms else 0,
              newest=D.date.max().date().isoformat() if len(D) else "", loc_t3=int(loc.evidence_tier.isin(["T3", "T4"]).sum()), loc_fc=int(loc.forecast.sum()))
    g = []
    if st["by_level"][1] == 0: g.append("no_country")
    if st["loc_t3"] == 0: g.append("no_local_t3")
    if st["loc_fc"] == 0: g.append("no_local_fc")
    if terms and st["n_species"] == 0: g.append("no_species")
    if st["newest"] and (as_of - pd.Timestamp(st["newest"])).days > 730: g.append("stale")
    return dict(top=pick, all=D, stats=st, gaps=g)


def eligible(p, ev, rccmap):
    aud, c = p["audience"], ev["country"]
    if p["pathogens"] and not any(k in (ev["pathogen"] + " " + (ev.get("label") or "")).lower() for k in p["pathogens"]): return None   # le destinataire a restreint ses maladies
    concerned = {x.lower() for x in [c] + _list(ev.get("at_risk_countries"))}
    if aud in ("africa_cdc", "analyst"): return "all"
    if aud == "partner": return "all" if ev.get("verification") == "confirmed" else None
    if aud == "moh": return "moh" if concerned & set(p["countries"]) else None
    if aud == "rcc":
        if concerned & set(p["countries"]) or (p.get("rcc") and p["rcc"] == rccmap.get(c, "").lower()): return "rcc"
        return None
    return None


def card(r, T, lang):
    en = lang == "en"
    path_model = S.MODEL_EN.get(r.model_class_v2, r.model_class_v2) if en else r.model_class_v2
    tier = (S.TIER_EN if en else S.TIER_FR).get(r.evidence_tier, "")
    ctry = r.countries_name or ("Africa (not specified)" if en else "Afrique (non précisé)")
    spec = ("<span style='background:#F0B323;color:#0F2E1B;border-radius:3px;padding:1px 6px;margin-right:6px'>%s</span>" % T["spec"]) if bool(getattr(r, "species", False)) else ""
    return ("<tr><td style='padding:0 0 10px 0'><div style='border:1px solid #E1E7E3;border-left:5px solid #1A5632;border-radius:6px;background:#FFFFFF;padding:10px 12px'>"
            "<div style='font-size:11px;letter-spacing:.05em;text-transform:uppercase;color:#1A5632;font-weight:bold'>" + spec + "%s</div>"
            "<div style='font-size:15px;line-height:1.35;margin:4px 0 6px'><a href='%s' style='color:#1A5632;text-decoration:none;font-weight:bold'>%s</a></div>"
            "<div style='font-size:12.5px;color:#33413A;line-height:1.5'>%s<br>%s &middot; %s %s (%s) &middot; %s</div></div></td></tr>") % (
        html.escape(T["lv"][int(r.level)]), html.escape(r.url), html.escape(r.title), html.escape(ctry), html.escape(path_model),
        "Evidence" if en else "Preuve", r.evidence_tier, html.escape(tier), html.escape(str(r.pub_year)))


def build(ev, K, p, today, lang, contact="", why=""):
    T = L[lang]; en = lang == "en"; st = K["stats"]
    path = S.PATH_EN.get(ev["pathogen"], ev["pathogen"]) if en else ev["pathogen"]
    label = ev.get("label") or path
    n = st["n"]
    subject = (T["subj"] % (label, ev["country"], n, st["n_t3"])) if n else (T["subj0"] % (label, ev["country"]))
    who = (T["hello"] % html.escape(p["name"])) if p.get("name") else T["hello0"]
    dash = S.dash_url()
    btn = ("<p style='margin:14px 0 4px'><a href='%s' style='background:#1A5632;color:#FFFFFF;text-decoration:none;padding:10px 18px;border-radius:5px;font-weight:bold;font-size:14px;display:inline-block'>%s</a></p>" % (html.escape(dash), T["dash"])) if dash else ""
    cards = "".join(card(r, T, lang) for r in K["top"].itertuples())
    lines_ex = []
    if n:
        tiers = ", ".join("%s: %d" % (t, v) for t, v in st["by_tier"].items() if v)
        lines_ex.append(T["tot"] % (n, tiers))
        lines_ex.append(T["t3"] % st["n_t3"] + "; " + T["fc"] % st["n_forecast"] + ("; " + T["sp"] % (st["n_species"], label) if (ev.get("species_terms") or "").strip() else "") + ".")
        geo = ", ".join("%s: %d" % (T["lv"][k], v) for k, v in st["by_level"].items() if v) + "."
        lines_ex.append(geo[0].upper() + geo[1:])
        lines_ex.append(T["newest"] % S.date_long(st["newest"], lang) + ".")
    else:
        lines_ex.append(T["none"])
    gaps = []
    for g in K["gaps"]:
        arg = {"no_country": ev["country"], "no_local_t3": ev["country"], "no_local_fc": ev["country"], "no_species": label, "stale": S.date_long(st["newest"], lang)}[g]
        gaps.append(T["gaps"][g] % arg)
    if not gaps: gaps = [T["gaps"]["none"]]
    li = lambda xs: "<ul style='margin:4px 0 0 18px;padding:0;font-size:13px;color:#33413A;line-height:1.55'>" + "".join("<li>%s</li>" % html.escape(x) for x in xs) + "</ul>"
    h2 = lambda t: "<div style='font-size:14px;font-weight:bold;color:#0F2E1B;margin:16px 0 6px;border-bottom:2px solid #F0B323;padding-bottom:3px'>%s</div>" % t
    ver = T["verv"].get(ev.get("verification", ""), ev.get("verification", ""))
    box = ("<div style='background:#FFF8E1;border:1px solid #F0B323;border-radius:6px;padding:8px 12px;font-size:13px;color:#33413A;line-height:1.5'><b>%s :</b> %s &ndash; %s<br><b>%s :</b> %s &nbsp; <b>%s :</b> %s &nbsp; <b>%s :</b> %s</div>") % (
        T["ev"], html.escape(label), html.escape(ev["country"]), T["dt_"], S.date_long(ev["event_date"], lang), T["ver"], html.escape(ver),
        T["src"], ("<a href='%s' style='color:#1A5632'>%s</a>" % (html.escape(ev.get("source_url", "")), html.escape(ev.get("source", "")))) if ev.get("source_url") else html.escape(ev.get("source", "")))
    pre = subject
    body = ("<div style='display:none;max-height:0;overflow:hidden;opacity:0;font-size:1px;color:#F3F6F4'>" + html.escape(pre) + "</div>"
            "<div style='background:#F3F6F4;padding:16px 0;font-family:Arial,Helvetica,sans-serif'><table role='presentation' width='100%' cellpadding='0' cellspacing='0'><tr><td align='center'>"
            "<table role='presentation' width='640' cellpadding='0' cellspacing='0' style='max-width:640px;width:100%'>"
            "<tr><td style='background:#1A5632;padding:16px 18px;border-bottom:4px solid #F0B323;border-radius:6px 6px 0 0'>"
            "<div style='color:#FFFFFF;font-size:19px;font-weight:bold'>PREIS-Modeling &middot; " + T["title"] + "</div>"
            "<div style='color:#DCEBE1;font-size:12px;margin-top:2px'>Pan-African Real-time Epidemiological Intelligence System &middot; Africa CDC</div></td></tr>"
            "<tr><td style='background:#FFFFFF;padding:16px 18px'><div style='font-size:12px;color:#6B7A72'>" + S.date_long(today, lang) + "</div>"
            "<p style='font-size:14px;color:#0F2E1B;margin:8px 0 6px'>" + who + "</p>"
            "<p style='font-size:14px;color:#0F2E1B;margin:0 0 8px'>" + (T["lead"] % (html.escape(label), html.escape(ev["country"]), S.date_long(ev["event_date"], lang))) + "</p>" + box + btn
            + (h2(T["read"]) + "<table role='presentation' width='100%' cellpadding='0' cellspacing='0'>" + cards + "</table>" if n else "")
            + h2(T["exists"]) + li(lines_ex) + h2(T["missing"]) + li(gaps) +
            "<div style='border-top:1px solid #E1E7E3;margin-top:14px;padding-top:10px;font-size:12px;color:#5F6B66;line-height:1.55'>" + T["disc"] + "<br>"
            + (html.escape(T["conf"] % why) + "<br>" if why else "") + T["unsub"] + ((T["contactw"] % html.escape(contact)) if contact else "") + ". Africa CDC &middot; PREIS."
            + (("<br><a href='%s' style='color:#1A5632'>%s</a>" % (html.escape(dash), html.escape(dash))) if dash else "") + "</div></td></tr></table></td></tr></table></div>")
    txt = [subject, S.date_long(today, lang), "", re.sub("<[^>]+>", "", T["lead"] % (label, ev["country"], S.date_long(ev["event_date"], lang))), "", T["read"].upper()]
    txt += ["- [%s] %s | %s | %s %s | %s" % (T["lv"][int(r.level)], r.title, r.countries_name, "Evidence" if en else "Preuve", r.evidence_tier, r.url) for r in K["top"].itertuples()]
    txt += ["", T["exists"].upper()] + ["- " + x for x in lines_ex] + ["", T["missing"].upper()] + ["- " + x for x in gaps] + ["", re.sub("<[^>]+>", "", T["disc"])]
    if dash: txt += ["", dash]
    return subject, body, "\n".join(txt)


def get_event(E, eid):
    r = E[E.event_id == eid]
    if r.empty: raise SystemExit("evenement inconnu : " + eid)
    return r.iloc[0].to_dict()


def cmd_preview(a):
    R, ref, E = load_register(), load_ref(), load_events()
    ev = get_event(E, a.preview); today = dt.date.today().isoformat()
    as_of = a.as_of or today
    K = kit(R, ev, ref, as_of)
    p = S.profile(dict(email="apercu", audience=a.audience, language=a.lang, countries=ev["country"], name=""))
    subj, body, txt = build(ev, K, p, as_of, a.lang, os.environ.get("PREIS_CONTACT", ""), L[a.lang]["aud"].get(a.audience, ""))
    os.makedirs(OUT, exist_ok=True)
    f = os.path.join(OUT, "preview_%s_%s_%s.html" % (ev["event_id"], a.audience, a.lang))
    open(f, "w", encoding="utf-8").write("<!-- sujet : %s -->\n%s" % (html.escape(subj), body))
    print("SIMULATION (aucun envoi) |", subj); print("etudes :", K["stats"]["n"], "| lacunes :", K["gaps"], "| fichier :", f)
    for r in K["top"].itertuples(): print("  niveau %d | %s | %s | %s" % (r.level, r.evidence_tier, r.pub_year, r.title[:95]))


def cmd_replay(a):
    R, ref, E = load_register(), load_ref(), load_events()
    rows = []; os.makedirs(OUT, exist_ok=True)
    for _, e in E.iterrows():
        ev = e.to_dict(); d0 = pd.Timestamp(ev["event_date"])
        K = kit(R, ev, ref, d0); Kall = kit(R, ev, ref, dt.date.today())
        D = Kall["all"]
        after = D[(D.date > d0)]
        loc_after = after[after.level <= 2]
        st = K["stats"]
        rows.append(dict(event_id=ev["event_id"], event_date=ev["event_date"], pathogen=ev["pathogen"], country=ev["country"], n_asof=st["n"], n_country=st["by_level"][1], n_region=st["by_level"][2],
                         n_continental=st["by_level"][3], n_analogue=st["by_level"][4], n_t3plus=st["n_t3"], n_forecast=st["n_forecast"], n_species=st["n_species"], newest=st["newest"],
                         gaps="|".join(K["gaps"]), n_local_after_90d=int((loc_after.date <= d0 + pd.Timedelta(days=90)).sum()), n_local_after_365d=int((loc_after.date <= d0 + pd.Timedelta(days=365)).sum()),
                         n_species_after_365d=int((after[after.species].date <= d0 + pd.Timedelta(days=365)).sum()) if (ev.get("species_terms") or "").strip() else "",
                         top_titles=" || ".join(K["top"].title.str.slice(0, 90))))
        for lang in ("fr", "en"):
            p = S.profile(dict(email="apercu", audience="africa_cdc", language=lang))
            s, b, t = build(ev, K, p, ev["event_date"], lang, "", L[lang]["aud"]["africa_cdc"])
            open(os.path.join(OUT, "replay_%s_%s.html" % (ev["event_id"], lang)), "w", encoding="utf-8").write("<!-- sujet : %s -->\n%s" % (html.escape(s), b))
    sheet = []   # feuille de pertinence pour le panel humain : la pertinence des 5 etudes de tete ne peut PAS etre jugee par la machine
    for _, e in E.iterrows():
        ev = e.to_dict(); K = kit(R, ev, ref, pd.Timestamp(ev["event_date"]))
        for k, r in enumerate(K["top"].itertuples(), 1):
            sheet.append(dict(event_id=ev["event_id"], rank=k, title=r.title, url=r.url, level=int(r.level), evidence_tier=r.evidence_tier, model_class=r.model_class_v2, relevant_0_1_2="", reviewer="", comment=""))
    pd.DataFrame(sheet).to_csv(os.path.join(OUT, "replay_relevance_sheet.csv"), index=False, encoding="utf-8-sig")
    df = pd.DataFrame(rows); df.to_csv(os.path.join(OUT, "replay_summary.csv"), index=False, encoding="utf-8")
    print(df.drop(columns=["top_titles"]).to_string(index=False))
    for r in rows: print("\n", r["event_id"], "\n   " + r["top_titles"].replace(" || ", "\n   "))


def cmd_run(a):
    R, ref, E = load_register(), load_ref(), load_events()
    dry = os.environ.get("PREIS_DRY_RUN", "true").lower() != "false"
    live = os.environ.get("PREIS_EVENTS_LIVE", "false").lower() == "true"
    contact = os.environ.get("PREIS_CONTACT", ""); today = dt.date.today().isoformat()
    rp = os.environ.get("PREIS_RECIPIENTS_PATH", "")
    rows = list(csv.DictReader(open(rp, encoding="utf-8-sig"))) if rp and os.path.exists(rp) else []
    profs = []
    for r in rows:
        p = S.profile(r); p["rcc"] = (r.get("rcc") or "").strip().lower()
        if p["email"]: profs.append(p)
    done = pd.read_csv(ELOG, dtype=str, keep_default_na=False) if os.path.exists(ELOG) else pd.DataFrame(columns=["event_id", "rcpt", "sent_on"])
    A = E[(E.active.str.lower() == "yes")]
    todo = A[A.validated_by.str.strip() != ""]
    print("simulation" if (dry or not live) else "ENVOI REEL", "| evenements actifs :", len(A), "| actifs ET valides par un humain :", len(todo), "| destinataires :", len(profs))
    for _, e in A[A.validated_by.str.strip() == ""].iterrows(): print("  BLOQUE (non valide) :", e.event_id, "- renseigner validated_by pour autoriser")
    send = []
    os.makedirs(OUT, exist_ok=True)
    for _, e in todo.iterrows():
        ev = e.to_dict(); K = kit(R, ev, ref, today)
        for p in (profs or [S.profile(dict(email="apercu", audience="africa_cdc"))]):
            why = eligible(p, ev, ref)
            if not why: continue
            h = S.rcpt_hash(p["email"])
            if ((done.event_id == ev["event_id"]) & (done.rcpt == h)).any(): continue
            subj, body, txt = build(ev, K, p, today, p["lang"] if p["lang"] in L else "en", contact, L[p["lang"] if p["lang"] in L else "en"]["aud"].get(p["audience"], ""))
            open(os.path.join(OUT, "event_%s_%s.html" % (ev["event_id"], p["audience"])), "w", encoding="utf-8").write("<!-- sujet : %s -->\n%s" % (html.escape(subj), body))
            send.append((ev, p, h, subj, body, txt))
    if dry or not live or not profs:
        print("aucun email envoye (simulation, ou PREIS_EVENTS_LIVE != true, ou pas de destinataires). Apercus :", OUT); return
    ctx = ssl.create_default_context(); rec = []
    with smtplib.SMTP_SSL(os.environ.get("SMTP_HOST", "smtp.gmail.com"), int(os.environ.get("SMTP_PORT", "465")), context=ctx) as s:
        s.login(os.environ["SMTP_USER"], os.environ["SMTP_PASS"])
        for ev, p, h, subj, body, txt in send:
            m = EmailMessage(); m["Subject"] = subj; m["From"] = os.environ.get("ALERT_FROM", os.environ["SMTP_USER"]); m["To"] = p["email"]
            m.set_content(txt); m.add_alternative(body, subtype="html"); s.send_message(m)
            rec.append(dict(event_id=ev["event_id"], rcpt=h, sent_on=today))
    if rec:
        os.makedirs(os.path.dirname(ELOG), exist_ok=True)
        pd.concat([done, pd.DataFrame(rec)]).to_csv(ELOG, index=False)
    print("envoi termine : %d message(s), journal mis a jour" % len(rec))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview"); ap.add_argument("--as-of"); ap.add_argument("--lang", default="en", choices=["en", "fr"])
    ap.add_argument("--audience", default="africa_cdc"); ap.add_argument("--replay", action="store_true"); ap.add_argument("--run", action="store_true")
    a = ap.parse_args()
    if a.preview: cmd_preview(a)
    elif a.replay: cmd_replay(a)
    elif a.run: cmd_run(a)
    else: ap.print_help()


if __name__ == "__main__":
    main()
