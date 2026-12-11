"""Controle de sante de la surveillance des epidemies (s'execute dans GitHub Actions, aucune dependance externe).

Lit : data/events/watch_status.json, data/events/events.csv, data/outputs/alerting/event_log.csv
Ecrit : data/events/health.md (publie par le workflow) et data/events/health_state.json (anti-repetition des notifications)

Sortie : code 1 UNIQUEMENT en cas de panne (pas de lecture reussie de la source OMS depuis plus de MAX_AGE_H heures)
         -> le job echoue et GitHub previent le proprietaire du depot.
Notification e-mail au proprietaire (optionnelle) : variable PREIS_OWNER_EMAIL + SMTP_USER / SMTP_PASS deja utilises par les alertes.
         Un message part seulement quand quelque chose de NOUVEAU apparait (panne, nouvel evenement, evenement en attente de validation,
         envoi reel). Jamais le meme message deux fois. Aucun destinataire de la riposte n'est concerne : proprietaire uniquement.
"""
import argparse, csv, datetime as dt, json, os, smtplib, ssl, sys
from email.message import EmailMessage

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
STATUS = os.path.join(root, "data", "events", "watch_status.json")
EVENTS = os.path.join(root, "data", "events", "events.csv")
ELOG = os.path.join(root, "data", "outputs", "alerting", "event_log.csv")
HEALTH = os.path.join(root, "data", "events", "health.md")
STATE = os.path.join(root, "data", "events", "health_state.json")
MAX_AGE_H = 24   # la surveillance tourne toutes les 3 h : 24 h sans succes = panne


def _rows(path):
    if not os.path.exists(path): return []
    with open(path, encoding="utf-8", newline="") as f: return list(csv.DictReader(f))


def _json(path):
    try:
        with open(path, encoding="utf-8") as f: return json.load(f)
    except Exception:
        return {}


def check(now):
    """Retourne (codes, lignes de rapport). Chaque code est un fait NOUVEAU susceptible de notifier le proprietaire."""
    st, ev, log, state = _json(STATUS), _rows(EVENTS), _rows(ELOG), _json(STATE)
    codes, lines = [], []
    ls = st.get("last_success")
    age = None
    if ls:
        try: age = (now - dt.datetime.fromisoformat(ls)).total_seconds() / 3600
        except ValueError: age = None
    if age is None:
        codes.append("OUTAGE"); lines.append("PANNE : aucune lecture reussie de la source OMS enregistree.")
    elif age > MAX_AGE_H:
        codes.append("OUTAGE"); lines.append("PANNE : derniere lecture reussie il y a %.0f h (seuil %d h)." % (age, MAX_AGE_H))
    else:
        lines.append("Source OMS : derniere lecture reussie il y a %.1f h, %s avis lus (%s)." % (age, st.get("items_read", "?"), st.get("last_message", "")))
    if st.get("last_message") not in (None, "ok") and "OUTAGE" not in codes:
        lines.append("Avertissement de la derniere lecture : %s" % st.get("last_message"))
    known = set(state.get("known_events", []))
    ids = [e["event_id"] for e in ev]
    if known:  # la premiere execution memorise seulement l'existant
        for i in ids:
            if i not in known: codes.append("NEW:" + i); lines.append("Nouvel evenement : %s" % i)
    active = [e for e in ev if (e.get("active") or "").lower() == "yes"]
    pending = [e for e in active if not (e.get("validated_by") or "").strip()]
    for e in pending: codes.append("PENDING:" + e["event_id"])
    lines.append("Evenements actifs : %d ; en attente de validation humaine : %d%s" % (len(active), len(pending), (" (" + ", ".join(e["event_id"] for e in pending) + ")") if pending else ""))
    n_sent = len(log)
    if state.get("sent_rows") is not None and n_sent > state["sent_rows"]:
        codes.append("SENT:%d" % n_sent); lines.append("ENVOI REEL : %d ligne(s) ajoutee(s) au journal des envois." % (n_sent - state["sent_rows"]))
    lines.append("Journal des envois : %d ligne(s) au total." % n_sent)
    return codes, lines, ids, n_sent


def _html(subject, body):
    """Version HTML de la notification proprietaire, meme charte que les e-mails d'alerte (texte brut conserve en alternative)."""
    import html as H
    dash = (os.environ.get("PREIS_DASHBOARD_URL", "").strip() or "https://zrhyacinthepreis26.shinyapps.io/modeling/") if os.environ.get("PREIS_EMAIL_DASH_LINK", "").strip().lower() == "true" else ""
    rows = "".join("<p style='margin:0 0 6px;font-size:13px;color:#33413A;line-height:1.5'>%s</p>" % H.escape(l) for l in body.splitlines() if l.strip())
    return ("<div style='background:#F3F6F4;padding:16px 0;font-family:Arial,Helvetica,sans-serif'><table role='presentation' width='100%' cellpadding='0' cellspacing='0'><tr><td align='center'>"
            "<table role='presentation' width='640' cellpadding='0' cellspacing='0' style='max-width:640px;background:#FFFFFF;border:1px solid #D5DED8'>"
            "<tr><td style='background:#1A5632;padding:14px 20px;color:#FFFFFF'><b style='font-size:18px'>PREIS-Modeling</b><br><span style='font-size:12px'>Pan-African Real-time Epidemiological Intelligence System &middot; Africa CDC</span></td></tr>"
            "<tr><td style='padding:18px 20px'><p style='margin:0 0 10px;font-size:15px;color:#0F2E1B'><b>" + H.escape(subject) + "</b></p>" + rows +
            (("<p style='margin:14px 0 4px'><a href='" + H.escape(dash) + "' style='background:#1A5632;color:#FFFFFF;text-decoration:none;padding:10px 18px;border-radius:5px;font-weight:bold;font-size:14px;display:inline-block'>Open the PREIS-Modeling dashboard</a></p>") if dash else "") + "</td></tr>"
            "<tr><td style='padding:12px 20px;font-size:11px;color:#5A6B62;border-top:1px solid #D5DED8'>Internal monitoring message (owner only). Africa CDC &middot; PREIS." + (("<br>Dashboard: <a href='" + H.escape(dash) + "' style='color:#1A5632'>" + H.escape(dash) + "</a>") if dash else "") + "</td></tr>"
            "</table></td></tr></table></div>")


def notify(subject, body):
    to = os.environ.get("PREIS_OWNER_EMAIL", "").strip()
    if not (to and os.environ.get("SMTP_USER") and os.environ.get("SMTP_PASS")):
        print("[notification proprietaire non envoyee : PREIS_OWNER_EMAIL ou SMTP absent]"); return False
    try:
        m = EmailMessage(); m["Subject"] = subject; m["From"] = os.environ.get("ALERT_FROM", os.environ["SMTP_USER"]); m["To"] = to; m.set_content(body)
        m.add_alternative(_html(subject, body), subtype="html")   # meme charte que les alertes (vert PREIS, lien du tableau de bord)
        with smtplib.SMTP_SSL(os.environ.get("SMTP_HOST", "smtp.gmail.com"), int(os.environ.get("SMTP_PORT", "465")), context=ssl.create_default_context()) as s:
            s.login(os.environ["SMTP_USER"], os.environ["SMTP_PASS"]); s.send_message(m)
        return True
    except Exception as e:   # un echec d'e-mail ne doit jamais masquer le controle lui-meme
        print("[notification proprietaire en echec : %s]" % e); return False


def main(argv=None):
    ap = argparse.ArgumentParser(); ap.add_argument("--now", help="horodatage ISO (tests)"); ap.add_argument("--no-mail", action="store_true")
    a = ap.parse_args(argv)
    now = dt.datetime.fromisoformat(a.now) if a.now else dt.datetime.now(dt.timezone.utc)
    codes, lines, ids, n_sent = check(now)
    stamp = now.strftime("%Y-%m-%dT%H:%M:%SZ")
    report = "# PREIS-Modeling : sante de la surveillance\n\nContrôle du %s\n\n%s\n" % (stamp, "\n".join("- " + l for l in lines))
    os.makedirs(os.path.dirname(HEALTH), exist_ok=True)
    open(HEALTH, "w", encoding="utf-8").write(report)
    print(report)
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8").write(report + "\n")
    state = _json(STATE)
    notified = set(state.get("notified", []))
    fresh = [c for c in codes if c not in notified]
    if fresh and not a.no_mail:
        if notify("[PREIS-Modeling] Surveillance : %s" % ", ".join(fresh), report + "\nCe message n'est envoye qu'une fois par fait nouveau. Aucune alerte n'a ete envoyee aux destinataires de la riposte par ce controle."):
            notified |= set(fresh)
    # un fait disparu (panne resolue, evenement valide) pourra etre notifie a nouveau s'il revient
    notified &= set(codes)
    json.dump({"known_events": ids, "sent_rows": n_sent, "notified": sorted(notified), "checked": stamp}, open(STATE, "w", encoding="utf-8"), indent=1)
    return 1 if "OUTAGE" in codes else 0


if __name__ == "__main__":
    sys.exit(main())
