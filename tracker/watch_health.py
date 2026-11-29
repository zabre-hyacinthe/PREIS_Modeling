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


def notify(subject, body):
    to = os.environ.get("PREIS_OWNER_EMAIL", "").strip()
    if not (to and os.environ.get("SMTP_USER") and os.environ.get("SMTP_PASS")):
        print("[notification proprietaire non envoyee : PREIS_OWNER_EMAIL ou SMTP absent]"); return False
    try:
        m = EmailMessage(); m["Subject"] = subject; m["From"] = os.environ.get("ALERT_FROM", os.environ["SMTP_USER"]); m["To"] = to; m.set_content(body)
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
