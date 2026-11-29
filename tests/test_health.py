import contextlib, io, json, os, sys, tempfile
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tracker"))
import watch_health as H

NOW = "2026-11-29T12:00:00+00:00"
HDR = "event_id,event_date,pathogen,label,species_terms,country,at_risk_countries,verification,active,validated_by,source,source_url,note\n"


def run(d, status=None, events="", log=None, mail=None):
    H.STATUS, H.EVENTS, H.ELOG = [os.path.join(d, n) for n in ("st.json", "ev.csv", "log.csv")]
    H.HEALTH, H.STATE = os.path.join(d, "health.md"), os.path.join(d, "state.json")
    if status is not None: json.dump(status, open(H.STATUS, "w"))
    open(H.EVENTS, "w").write(HDR + events)
    if log is not None: open(H.ELOG, "w").write("event_id,rcpt,sent_on\n" + log)
    sent = []
    H.notify = lambda s, b: (sent.append(s), True)[1] if mail else False
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf): rc = H.main(["--now", NOW])
    return rc, buf.getvalue(), sent


ok = {"last_success": "2026-11-29T10:00:00+00:00", "last_message": "ok", "items_read": 50}
ev1 = "E1,2026-05-15,Mpox,m,,DR Congo,,confirmed,yes,,s,u,n\n"
with tempfile.TemporaryDirectory() as d:
    rc, out, sent = run(d, ok, ev1, mail=True)
    assert rc == 0 and "il y a 2.0 h" in out and "en attente de validation humaine : 1" in out
    assert sent == ["[PREIS-Modeling] Surveillance : PENDING:E1"]                    # 1re fois : notifie l'attente de validation
    rc, out, sent = run(d, ok, ev1, mail=True); assert sent == []                      # jamais deux fois le meme fait
    rc, out, sent = run(d, ok, ev1 + "E2,2026-11-29,Cholera,c,,Kenya,,confirmed,yes,AUTO:WHO-DON,s,u,n\n", mail=True)
    assert "NEW:E2" in sent[0] and "Nouvel evenement : E2" in out and "PENDING:E2" not in sent[0]   # nouvel evenement signale, valide : pas d'attente
    rc, out, sent = run(d, ok, ev1, log="E1,abc,2026-11-29\n", mail=True)
    assert "SENT:1" in sent[0] and "ENVOI REEL" in out                                   # tout envoi reel est signale
    old = dict(ok, last_success="2026-11-27T10:00:00+00:00")
    rc, out, sent = run(d, old, ev1, log="E1,abc,2026-11-29\n", mail=True)
    assert rc == 1 and "PANNE" in out and "OUTAGE" in sent[0]                            # panne : code 1 + notification
    rc, out, sent = run(d, old, ev1, log="E1,abc,2026-11-29\n", mail=True); assert rc == 1 and sent == []   # code 1 persiste, e-mail une seule fois
    rc, out, sent = run(d, ok, ev1, log="E1,abc,2026-11-29\n", mail=True); assert rc == 0                    # retour a la normale
    assert os.path.exists(H.HEALTH) and "Contrôle du 2026-11-29" in open(H.HEALTH, encoding="utf-8").read()
with tempfile.TemporaryDirectory() as d:
    rc, out, sent = run(d, None, "", mail=False); assert rc == 1 and "aucune lecture reussie" in out    # aucun statut = panne, pas de plantage
    rc, out, sent = run(d, ok, ev1, mail=False); assert rc == 0                                          # sans e-mail configure : le controle fonctionne quand meme
print("health tests ok")
