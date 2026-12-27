#!/usr/bin/env python3
"""notifications.py — persistent notification history for mydots.

Stored in mydots.db next to the other state tables (created on demand):

  notifications  every notification received by the Quickshell daemon:
                   id, ts, app_name, app_icon, summary, body, critical,
                   read_at (0 = unseen, else unix seconds)

CLI (all output JSON):
  notifications.py add '<json>'   store a notification object
                                  {ts?, app, icon, summary, body, critical}
  notifications.py list [--limit N]
                                  newest-first history + total / unread counts
  notifications.py seen           mark every unseen entry as read
  notifications.py delete <id>    remove one entry
  notifications.py clear          remove all history

Pruned to 200 entries / 30 days by default
(MYDOTS_NOTIF_MAX_ENTRIES, MYDOTS_NOTIF_MAX_AGE_DAYS).
"""
import json
import os
import sqlite3
import sys
import time
from pathlib import Path

HOME = Path.home()
XDG_STATE = Path(os.environ.get("XDG_STATE_HOME") or str(HOME / ".local" / "state"))
STATE_DIR = Path(os.environ.get("MYDOTS_STATE") or str(XDG_STATE / "mydots"))
DB_PATH = STATE_DIR / "mydots.db"

MAX_ENTRIES = max(1, int(os.environ.get("MYDOTS_NOTIF_MAX_ENTRIES", "200")))
MAX_AGE_DAYS = max(0, int(os.environ.get("MYDOTS_NOTIF_MAX_AGE_DAYS", "30")))

MAX_SUMMARY = 1000
MAX_BODY = 8000
MAX_APP = 120
MAX_ICON = 512


def _connect():
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    con = sqlite3.connect(str(DB_PATH), timeout=5)
    con.execute("PRAGMA busy_timeout = 5000")
    con.execute("PRAGMA journal_mode = WAL")
    con.execute("PRAGMA synchronous = NORMAL")
    con.execute(
        "CREATE TABLE IF NOT EXISTS notifications ("
        "id INTEGER PRIMARY KEY AUTOINCREMENT, "
        "ts INTEGER NOT NULL, "
        "app_name TEXT NOT NULL DEFAULT '', "
        "app_icon TEXT NOT NULL DEFAULT '', "
        "summary TEXT NOT NULL DEFAULT '', "
        "body TEXT NOT NULL DEFAULT '', "
        "critical INTEGER NOT NULL DEFAULT 0, "
        "read_at INTEGER NOT NULL DEFAULT 0)"
    )
    con.execute(
        "CREATE INDEX IF NOT EXISTS notifications_ts "
        "ON notifications(ts DESC, id DESC)"
    )
    con.commit()
    return con


def _prune(con, now):
    if MAX_AGE_DAYS > 0:
        con.execute(
            "DELETE FROM notifications WHERE ts < ?",
            (now - MAX_AGE_DAYS * 86400,),
        )
    cur = con.execute(
        "DELETE FROM notifications WHERE id NOT IN ("
        "SELECT id FROM notifications ORDER BY ts DESC, id DESC LIMIT ?)",
        (MAX_ENTRIES,),
    )
    con.commit()


def _text(value, limit):
    if value is None:
        return ""
    s = str(value)
    # NUL breaks SQLite text / QML consumers; trim very long payloads.
    s = s.replace("\x00", "")
    return s[:limit]


def _counts(con):
    total = con.execute("SELECT COUNT(*) FROM notifications").fetchone()[0]
    unread = con.execute(
        "SELECT COUNT(*) FROM notifications WHERE read_at = 0"
    ).fetchone()[0]
    return int(total), int(unread)


def cmd_add(raw):
    try:
        obj = json.loads(raw)
    except Exception as exc:
        return {"ok": False, "error": f"invalid json: {exc}"}
    if not isinstance(obj, dict):
        return {"ok": False, "error": "notification must be a JSON object"}

    now = int(time.time())
    try:
        ts = int(obj.get("ts") or now)
    except (TypeError, ValueError):
        ts = now
    app = _text(obj.get("app"), MAX_APP)
    icon = _text(obj.get("icon"), MAX_ICON)
    summary = _text(obj.get("summary"), MAX_SUMMARY)
    body = _text(obj.get("body"), MAX_BODY)
    critical = 1 if obj.get("critical") else 0

    con = _connect()
    try:
        cur = con.execute(
            "INSERT INTO notifications "
            "(ts, app_name, app_icon, summary, body, critical, read_at) "
            "VALUES (?, ?, ?, ?, ?, ?, 0)",
            (ts, app, icon, summary, body, critical),
        )
        con.commit()
        _prune(con, now)
        total, unread = _counts(con)
        return {"ok": True, "id": int(cur.lastrowid), "total": total,
                "unread": unread}
    finally:
        con.close()


def cmd_list(limit):
    con = _connect()
    try:
        _prune(con, int(time.time()))
        rows = con.execute(
            "SELECT id, ts, app_name, app_icon, summary, body, critical, read_at "
            "FROM notifications ORDER BY ts DESC, id DESC LIMIT ?",
            (limit,),
        ).fetchall()
        total, unread = _counts(con)
    finally:
        con.close()
    items = []
    for (row_id, ts, app, icon, summary, body, critical, read_at) in rows:
        items.append({
            "id": int(row_id),
            "ts": int(ts),
            "app": app,
            "icon": icon,
            "summary": summary,
            "body": body,
            "critical": bool(critical),
            "read": bool(read_at),
        })
    return {"ok": True, "items": items, "total": total, "unread": unread}


def cmd_seen():
    con = _connect()
    try:
        cur = con.execute(
            "UPDATE notifications SET read_at = ? WHERE read_at = 0",
            (int(time.time()),),
        )
        con.commit()
        return {"ok": True, "updated": int(cur.rowcount or 0)}
    finally:
        con.close()


def cmd_delete(raw_id):
    try:
        row_id = int(raw_id)
    except (TypeError, ValueError):
        return {"ok": False, "error": "invalid id"}
    con = _connect()
    try:
        cur = con.execute("DELETE FROM notifications WHERE id = ?", (row_id,))
        con.commit()
        total, unread = _counts(con)
        return {"ok": True, "deleted": bool(cur.rowcount), "total": total,
                "unread": unread}
    finally:
        con.close()


def cmd_clear():
    con = _connect()
    try:
        cur = con.execute("DELETE FROM notifications")
        con.commit()
        return {"ok": True, "cleared": int(cur.rowcount or 0)}
    finally:
        con.close()


def main():
    args = sys.argv[1:]
    cmd = args[0] if args else "list"

    if cmd == "add":
        if len(args) < 2:
            payload = {"ok": False, "error": "missing notification json"}
        else:
            payload = cmd_add(args[1])
    elif cmd == "list":
        limit = MAX_ENTRIES
        if len(args) >= 3 and args[1] == "--limit":
            try:
                limit = max(1, min(MAX_ENTRIES, int(args[2])))
            except ValueError:
                return _fail("invalid limit")
        payload = cmd_list(limit)
    elif cmd == "seen":
        payload = cmd_seen()
    elif cmd == "delete":
        if len(args) < 2:
            return _fail("missing id")
        payload = cmd_delete(args[1])
    elif cmd == "clear":
        payload = cmd_clear()
    else:
        return _fail(f"unknown command {cmd}")

    print(json.dumps(payload, ensure_ascii=False))
    return 0 if payload.get("ok") else 1


def _fail(message):
    print(json.dumps({"ok": False, "error": message}, ensure_ascii=False))
    return 1


if __name__ == "__main__":
    sys.exit(main())
