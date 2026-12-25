#!/usr/bin/env python3
"""state.py — one durable state store for mydots.

SQLite lives at $MYDOTS_STATE/mydots.db (default
$XDG_STATE_HOME/mydots/mydots.db, normally ~/.local/state/mydots/mydots.db).
Every shell setting is one JSON document in the `kv` table:

    layouts         bar / launcher / power / menu ids
    palette         colour palette id + custom base/accent
    system          mouse/touchpad sensitivity, scroll factor, switches
    shell_menu      last Super+U tab
    wallpaper       folder + path + picker style
    launcher_usage  app launch counts
    caffeine        bool

Cache (wallpaper thumbs, clipboard previews, cliphist's own db) is disposable
and stays in ~/.cache; config and assets stay in ~/.config / ~/.local/share.

On access the legacy JSON files in the state dir (layouts.json, palette.json,
system.json, shell-menu.json, wallpaper.json, launcher-usage.json) and
~/.local/state/caffeine_enabled are imported once and removed. The old
`theme` migration marker is removed once a palette exists in the store.

CLI:
    state.py get <key>          print stored JSON (exit 1 if missing)
    state.py set <key> <json>   validate + store JSON
    state.py delete <key>
    state.py keys               one key per line
    state.py migrate            explicit legacy import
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

LEGACY_JSON = {
    "layouts": "layouts.json",
    "palette": "palette.json",
    "system": "system.json",
    "shell_menu": "shell-menu.json",
    "wallpaper": "wallpaper.json",
    "launcher_usage": "launcher-usage.json",
}
LEGACY_CAFFEINE = XDG_STATE / "caffeine_enabled"


def _encode(value):
    return json.dumps(value, ensure_ascii=False, separators=(",", ":"))


def _connect():
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    con = sqlite3.connect(str(DB_PATH), timeout=5.0)
    con.execute("PRAGMA busy_timeout = 5000")
    con.execute("PRAGMA journal_mode = WAL")
    con.execute("PRAGMA synchronous = NORMAL")
    con.execute(
        "CREATE TABLE IF NOT EXISTS kv ("
        "key TEXT PRIMARY KEY, "
        "value TEXT NOT NULL, "
        "updated_at INTEGER NOT NULL)"
    )
    con.commit()
    _migrate_legacy(con)
    return con


def _insert_if_missing(con, key, value, now):
    con.execute(
        "INSERT OR IGNORE INTO kv (key, value, updated_at) VALUES (?, ?, ?)",
        (key, _encode(value), now),
    )


def _migrate_legacy(con):
    """Import old per-file state once, then unlink the legacy files."""
    now = int(time.time())
    existing = {row[0] for row in con.execute("SELECT key FROM kv")}
    changed = False

    for key, filename in LEGACY_JSON.items():
        path = STATE_DIR / filename
        if not path.is_file():
            continue
        if key not in existing:
            try:
                value = json.loads(path.read_text())
            except Exception:
                continue  # keep malformed file; never destroy unreadable state
            _insert_if_missing(con, key, value, now)
            existing.add(key)
        try:
            path.unlink()
        except OSError:
            pass
        changed = True

    if LEGACY_CAFFEINE.is_file():
        try:
            raw = LEGACY_CAFFEINE.read_text().strip().lower()
            enabled = raw in ("1", "true", "yes", "on")
            if "caffeine" not in existing:
                _insert_if_missing(con, "caffeine", enabled, now)
                existing.add("caffeine")
            LEGACY_CAFFEINE.unlink()
            changed = True
        except OSError:
            pass

    # once a palette exists, the old `theme` marker has nothing left to migrate
    theme_path = STATE_DIR / "theme"
    if "palette" in existing and theme_path.is_file():
        try:
            theme_path.unlink()
        except OSError:
            pass

    if changed:
        con.commit()


def state_get(key, default=None):
    """Return the decoded value for key, or default when missing."""
    con = _connect()
    try:
        row = con.execute("SELECT value FROM kv WHERE key = ?", (str(key),)).fetchone()
    finally:
        con.close()
    if row is None:
        return default
    try:
        return json.loads(row[0])
    except Exception:
        return default


def state_set(key, value):
    con = _connect()
    try:
        con.execute(
            "INSERT INTO kv (key, value, updated_at) VALUES (?, ?, ?) "
            "ON CONFLICT(key) DO UPDATE SET value = excluded.value, "
            "updated_at = excluded.updated_at",
            (str(key), _encode(value), int(time.time())),
        )
        con.commit()
    finally:
        con.close()


def state_delete(key):
    con = _connect()
    try:
        con.execute("DELETE FROM kv WHERE key = ?", (str(key),))
        con.commit()
    finally:
        con.close()


def state_keys():
    con = _connect()
    try:
        return [row[0] for row in con.execute("SELECT key FROM kv ORDER BY key")]
    finally:
        con.close()


def _raw_get(key):
    con = _connect()
    try:
        row = con.execute("SELECT value FROM kv WHERE key = ?", (str(key),)).fetchone()
        return row[0] if row else None
    finally:
        con.close()


def main(argv):
    cmd = argv[0] if argv else "keys"

    if cmd == "get":
        if len(argv) < 2:
            return 2
        raw = _raw_get(argv[1])
        if raw is None:
            return 1
        sys.stdout.write(raw + "\n")
        sys.stdout.flush()
        return 0

    if cmd == "set":
        if len(argv) < 3:
            return 2
        try:
            value = json.loads(argv[2])
        except Exception as exc:
            sys.stderr.write(f"state.py: invalid JSON for {argv[1]}: {exc}\n")
            return 2
        state_set(argv[1], value)
        return 0

    if cmd == "delete":
        if len(argv) < 2:
            return 2
        state_delete(argv[1])
        return 0

    if cmd == "keys":
        for key in state_keys():
            sys.stdout.write(key + "\n")
        return 0

    if cmd == "migrate":
        con = _connect()
        con.close()
        sys.stdout.write(json.dumps({"ok": True, "db": str(DB_PATH)}) + "\n")
        sys.stdout.flush()
        return 0

    sys.stderr.write(f"state.py: unknown command {cmd}\n")
    return 2


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
