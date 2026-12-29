#!/usr/bin/env python3
"""mail.py — query/actions for the mydots mail client.

All commands print one JSON object and exit 0 (errors: {"ok": false, ...}).

  mail.py summary [--limit N]   counts, account states + recent mail items
  mail.py list [--limit N] [--account EMAIL]
  mail.py message <id>          full cached body for the preview pane
  mail.py seen                  clear the "fresh" badge on all accounts
  mail.py mark <id> seen|unread update one message (IMAP + local DB)
  mail.py open <id>             open the message in Gmail (xdg-open)
  mail.py config                configured accounts (no passwords)
"""
import imaplib
import json
import os
import subprocess
import sys
import time
from urllib.parse import quote

SCRIPTS_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPTS_DIR not in sys.path:
    sys.path.insert(0, SCRIPTS_DIR)

import mail_lib as ml  # noqa: E402

IMAP_HOST = os.environ.get("MYDOTS_MAIL_IMAP_HOST", "imap.gmail.com")
IMAP_PORT = int(os.environ.get("MYDOTS_MAIL_IMAP_PORT", "993"))


def parse_limit(args, default=60):
    try:
        idx = args.index("--limit")
        return max(1, min(200, int(args[idx + 1])))
    except Exception:
        return default


def parse_account(args):
    try:
        idx = args.index("--account")
        return str(args[idx + 1]).strip().lower()
    except Exception:
        return ""


def err(message):
    return {"ok": False, "error": str(message)}


def cmd_config(args):
    try:
        accounts = ml.load_accounts()
    except Exception as exc:
        return err(exc)
    return {
        "ok": True,
        "accounts": [{"email": a["email"], "label": a["label"]} for a in accounts],
        "config": str(ml.CONFIG_PATH),
    }


def cmd_summary(args):
    limit = parse_limit(args)
    only = parse_account(args)
    try:
        accounts = ml.load_accounts()
    except Exception as exc:
        return err(exc)
    con = ml.connect()
    ml.ensure_schema(con)
    labels = {a["email"]: a["label"] for a in accounts}

    agg = {}
    if accounts:
        placeholders = ",".join("?" for _ in accounts)
        emails = [a["email"] for a in accounts]
        for row in con.execute(
            f"SELECT account, COUNT(*) AS total,"
            f" SUM(CASE WHEN unread = 1 THEN 1 ELSE 0 END) AS unread,"
            f" SUM(CASE WHEN fresh = 1 THEN 1 ELSE 0 END) AS fresh,"
            f" SUM(CASE WHEN fresh = 1 AND otp != '' THEN 1 ELSE 0 END) AS fresh_otp"
            f" FROM mail_messages WHERE account IN ({placeholders}) GROUP BY account",
            emails,
        ).fetchall():
            agg[row["account"]] = row

    states = {}
    for row in con.execute(
        "SELECT account, status, error, last_sync FROM mail_accounts_state"
    ).fetchall():
        states[row["account"]] = row

    account_list = []
    totals = {"unread": 0, "fresh": 0, "fresh_otp": 0, "total": 0}
    for a in accounts:
        email_addr = a["email"]
        row = agg.get(email_addr)
        st = states.get(email_addr)
        unread = int(row["unread"] or 0) if row else 0
        fresh = int(row["fresh"] or 0) if row else 0
        fresh_otp = int(row["fresh_otp"] or 0) if row else 0
        total = int(row["total"] or 0) if row else 0
        totals["unread"] += unread
        totals["fresh"] += fresh
        totals["fresh_otp"] += fresh_otp
        totals["total"] += total
        account_list.append({
            "email": email_addr,
            "label": a["label"],
            "unread": unread,
            "fresh": fresh,
            "fresh_otp": fresh_otp,
            "total": total,
            "status": str(st["status"]) if st else "starting",
            "error": str(st["error"]) if st else "",
            "last_sync": int(st["last_sync"] or 0) if st else 0,
        })

    items = []
    if accounts:
        emails = [a["email"] for a in accounts]
        where = f"account IN ({','.join('?' for _ in accounts)})"
        params = list(emails)
        if only and only in labels:
            where = "account = ?"
            params = [only]
        params.append(limit)
        rows = con.execute(
            f"SELECT * FROM mail_messages WHERE {where}"
            " ORDER BY received_at DESC, id DESC LIMIT ?",
            params,
        ).fetchall()
        items = [ml.row_to_item(r, labels) for r in rows]
    con.close()
    return {
        "ok": True,
        "configured": len(accounts),
        "updated": int(time.time()),
        "unread": totals["unread"],
        "fresh": totals["fresh"],
        "fresh_otp": totals["fresh_otp"],
        "total": totals["total"],
        "accounts": account_list,
        "items": items,
    }


def cmd_list(args):
    return cmd_summary(args)


def cmd_message(args):
    if not args:
        return err("usage: mail.py message <id>")
    try:
        mid = int(args[0])
    except ValueError:
        return err("invalid message id")
    con = ml.connect()
    ml.ensure_schema(con)
    row = con.execute("SELECT * FROM mail_messages WHERE id = ?", (mid,)).fetchone()
    labels = ml.account_labels()
    con.close()
    if row is None:
        return err("message not found")
    item = ml.row_to_item(row, labels)
    item["body"] = row["body"] or ""
    return {"ok": True, "item": item}


def cmd_seen(args):
    con = ml.connect()
    ml.ensure_schema(con)
    cur = con.execute("UPDATE mail_messages SET fresh = 0 WHERE fresh != 0")
    con.commit()
    cleared = cur.rowcount
    con.close()
    return {"ok": True, "cleared": int(cleared or 0)}


def _find_message(con, message_id):
    try:
        mid = int(message_id)
    except (TypeError, ValueError):
        return None
    return con.execute("SELECT * FROM mail_messages WHERE id = ?", (mid,)).fetchone()


def _account_credentials(email_addr):
    for a in ml.load_accounts():
        if a["email"] == email_addr.lower():
            return a
    return None


def cmd_mark(args):
    if len(args) < 2:
        return err("usage: mail.py mark <id> seen|unread")
    try:
        mid = int(args[0])
    except ValueError:
        return err("invalid message id")
    action = args[1].strip().lower()
    if action not in ("seen", "unread"):
        return err("action must be seen or unread")
    con = ml.connect()
    ml.ensure_schema(con)
    row = _find_message(con, mid)
    if row is None:
        con.close()
        return err("message not found")
    try:
        creds = _account_credentials(row["account"])
    except Exception as exc:
        con.close()
        return err(exc)
    if creds is None:
        con.close()
        return err("account not configured")
    conn = None
    try:
        conn = imaplib.IMAP4_SSL(IMAP_HOST, IMAP_PORT, timeout=30)
        typ, data = conn.login(creds["email"], creds["password"])
        if typ != "OK":
            raise imaplib.IMAP4.error("login failed")
        typ, data = conn.select("INBOX", readonly=False)
        if typ != "OK":
            raise imaplib.IMAP4.error("select INBOX failed")
        if action == "seen":
            typ, data = conn.uid("STORE", str(int(row["uid"])), "+FLAGS", "(\\Seen)")
        else:
            typ, data = conn.uid("STORE", str(int(row["uid"])), "-FLAGS", "(\\Seen)")
        if typ != "OK":
            raise imaplib.IMAP4.error(f"STORE failed: {data}")
        if action == "seen":
            con.execute(
                "UPDATE mail_messages SET unread = 0, fresh = 0 WHERE id = ?", (mid,))
        else:
            con.execute(
                "UPDATE mail_messages SET unread = 1 WHERE id = ?", (mid,))
        con.commit()
        return {"ok": True, "id": mid, "unread": action == "unread"}
    except Exception as exc:
        return err(exc)
    finally:
        if conn is not None:
            try:
                conn.logout()
            except Exception:
                pass
        con.close()


def gmail_url(row):
    email_addr = str(row["account"] or "")
    msgid = str(row["message_id"] or "").strip().strip("<>")
    base = "https://mail.google.com/mail/?authuser=" + quote(email_addr, safe="")
    if msgid:
        return base + "#search/" + quote("rfc822msgid:" + msgid, safe="")
    return base


def cmd_open(args):
    if not args:
        return err("usage: mail.py open <id>")
    try:
        mid = int(args[0])
    except ValueError:
        return err("invalid message id")
    con = ml.connect()
    ml.ensure_schema(con)
    row = _find_message(con, mid)
    con.close()
    if row is None:
        return err("message not found")
    url = gmail_url(row)
    try:
        subprocess.Popen(
            ["xdg-open", url],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
    except Exception as exc:
        return err(exc)
    return {"ok": True, "id": mid, "url": url}


COMMANDS = {
    "summary": cmd_summary,
    "list": cmd_list,
    "message": cmd_message,
    "config": cmd_config,
    "seen": cmd_seen,
    "mark": cmd_mark,
    "open": cmd_open,
}


def main(argv):
    if not argv or argv[0] not in COMMANDS:
        print(json.dumps({"ok": False, "error": "unknown command"}))
        return 0
    try:
        result = COMMANDS[argv[0]](argv[1:])
    except Exception as exc:
        result = err(f"{exc.__class__.__name__}: {exc}")
    print(json.dumps(result, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
