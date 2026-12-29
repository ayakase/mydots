#!/usr/bin/env python3
"""state.py — one durable state store for mydots.

SQLite lives at $MYDOTS_STATE/mydots.db (default
$XDG_STATE_HOME/mydots/mydots.db, normally ~/.local/state/mydots/mydots.db).

Tables (notifications is created and managed by scripts/notifications.py):

  kv          one JSON document per shell setting:
                layouts         bar / launcher / power / menu ids
                overlay         common dim-backdrop switch for panels
                palette         colour palette id + custom base/accent
                system          mouse/touchpad sensitivity, scroll factor, switches
                shell_menu      last Super+U tab
                wallpaper       folder + path + picker style
                launcher_usage  app launch counts
                caffeine        bool
                cava            optional visualiser overrides
  clipboard   clipboard history collected by wl-paste watchers:
                id, ts, kind (text|image), mime, size, sha256 UNIQUE,
                text, blob, width, height, trashed_at
  notifications  notification history captured by the Quickshell daemon:
                id, ts, app_name, app_icon, summary, body, critical, read_at
  mail_messages / mail_accounts_state
                recent Gmail inbox cache + extracted OTP codes and IMAP sync
                state, managed by scripts/maild.py and scripts/mail.py

Clipboard entries are deduplicated by sha256 (copying the same content again
bumps its timestamp and revives a trashed entry) and pruned to 300 entries /
30 days / 100 MiB by default (tune with MYDOTS_CLIP_MAX_ENTRIES,
MYDOTS_CLIP_MAX_AGE_DAYS, MYDOTS_CLIP_MAX_BYTES, MYDOTS_CLIP_MAX_ITEM_BYTES).
Deleting an entry moves it to trash (trashed_at set); trash is emptied after
30 days (MYDOTS_CLIP_TRASH_AGE_DAYS) or with `clipboard empty-trash`.

Cache (wallpaper thumbs, clipboard previews) is disposable and stays in
~/.cache; config and assets stay in ~/.config / ~/.local/share.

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

    state.py clipboard list [--trash]
    state.py clipboard store [text|image]   read raw bytes from stdin
    state.py clipboard get <id>             write raw bytes to stdout
    state.py clipboard copy <id>            put entry back on Wayland clipboard
    state.py clipboard delete <id>          move entry to trash
    state.py clipboard restore <id>         restore entry from trash
    state.py clipboard purge <id>           permanently delete one entry
    state.py clipboard empty-trash          permanently delete all trashed
    state.py clipboard clear                permanently delete everything
    state.py clipboard prune
    state.py clipboard import-cliphist      one-time import from cliphist CLI
"""
import hashlib
import json
import os
import shutil
import sqlite3
import struct
import subprocess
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

CLIP_MAX_ENTRIES = max(1, int(os.environ.get("MYDOTS_CLIP_MAX_ENTRIES", "300")))
CLIP_MAX_AGE_DAYS = max(0, int(os.environ.get("MYDOTS_CLIP_MAX_AGE_DAYS", "30")))
CLIP_MAX_TOTAL_BYTES = max(0, int(os.environ.get(
    "MYDOTS_CLIP_MAX_BYTES", str(100 * 1024 * 1024))))
CLIP_MAX_ITEM_BYTES = max(1, int(os.environ.get(
    "MYDOTS_CLIP_MAX_ITEM_BYTES", str(64 * 1024 * 1024))))
CLIP_TRASH_AGE_DAYS = max(0, int(os.environ.get(
    "MYDOTS_CLIP_TRASH_AGE_DAYS", "30")))

MIME_EXT = {
    "image/png": "png",
    "image/jpeg": "jpg",
    "image/gif": "gif",
    "image/webp": "webp",
    "image/bmp": "bmp",
    "image/svg+xml": "svg",
    "image/tiff": "tiff",
    "image/avif": "avif",
    "image/heic": "heic",
}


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
    con.execute(
        "CREATE TABLE IF NOT EXISTS clipboard ("
        "id INTEGER PRIMARY KEY AUTOINCREMENT, "
        "ts INTEGER NOT NULL, "
        "kind TEXT NOT NULL, "
        "mime TEXT NOT NULL, "
        "size INTEGER NOT NULL, "
        "sha256 TEXT NOT NULL UNIQUE, "
        "text TEXT, "
        "blob BLOB, "
        "width INTEGER NOT NULL DEFAULT 0, "
        "height INTEGER NOT NULL DEFAULT 0, "
        "trashed_at INTEGER NOT NULL DEFAULT 0)"
    )
    columns = {row[1] for row in con.execute("PRAGMA table_info(clipboard)")}
    if "trashed_at" not in columns:
        con.execute(
            "ALTER TABLE clipboard ADD COLUMN trashed_at INTEGER NOT NULL DEFAULT 0"
        )
    con.execute(
        "CREATE INDEX IF NOT EXISTS clipboard_ts ON clipboard(ts DESC, id DESC)"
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


# ── clipboard history ────────────────────────────────────────────────

def _sniff_mime(data):
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    if data.startswith(b"\xff\xd8\xff"):
        return "image/jpeg"
    if data[:6] in (b"GIF87a", b"GIF89a"):
        return "image/gif"
    if len(data) >= 12 and data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "image/webp"
    if data[:2] == b"BM":
        return "image/bmp"
    head = data[:512].lstrip()
    if head.startswith(b"<svg") or (head.startswith(b"<?xml") and b"<svg" in head):
        return "image/svg+xml"
    if data[:4] in (b"II*\x00", b"MM\x00*"):
        return "image/tiff"
    if len(data) >= 12 and data[4:8] == b"ftyp":
        brand = data[8:12]
        if brand in (b"avif", b"avis"):
            return "image/avif"
        if brand in (b"heic", b"heix", b"mif1", b"msf1"):
            return "image/heic"
    return "text/plain"


def _classify(data, kind_hint=None):
    hint = (kind_hint or "").strip().lower()
    sniffed = _sniff_mime(data)
    if hint == "text":
        return "text", "text/plain"
    if hint == "image":
        if not sniffed.startswith("image/"):
            sniffed = "application/octet-stream"
        return "image", sniffed
    if sniffed.startswith("image/"):
        return "image", sniffed
    return "text", "text/plain"


def _jpeg_dimensions(data):
    i = 2
    n = len(data)
    while i + 3 < n:
        if data[i] != 0xFF:
            i += 1
            continue
        while i < n and data[i] == 0xFF:
            i += 1
        if i >= n:
            break
        marker = data[i]
        i += 1
        if marker == 0x01 or 0xD0 <= marker <= 0xD9:
            continue
        if i + 1 >= n:
            break
        seglen = int.from_bytes(data[i:i + 2], "big")
        if seglen < 2:
            break
        if marker in (0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7,
                      0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF):
            if i + 7 <= n:
                height = int.from_bytes(data[i + 3:i + 5], "big")
                width = int.from_bytes(data[i + 5:i + 7], "big")
                return width, height
            break
        i += seglen
    return 0, 0


def _webp_dimensions(data):
    if len(data) < 30 or data[:4] != b"RIFF" or data[8:12] != b"WEBP":
        return 0, 0
    fourcc = data[12:16]
    try:
        if fourcc == b"VP8X":
            return (1 + int.from_bytes(data[24:27], "little"),
                    1 + int.from_bytes(data[27:30], "little"))
        if fourcc == b"VP8L" and len(data) >= 25:
            bits = int.from_bytes(data[21:25], "little")
            return (bits & 0x3FFF) + 1, ((bits >> 14) & 0x3FFF) + 1
        if fourcc == b"VP8 ":
            pos = data.find(b"\x9d\x01\x2a", 20, min(len(data), 64))
            if pos >= 0 and pos + 7 <= len(data):
                width = int.from_bytes(data[pos + 3:pos + 5], "little") & 0x3FFF
                height = int.from_bytes(data[pos + 5:pos + 7], "little") & 0x3FFF
                return width, height
    except Exception:
        pass
    return 0, 0


def _dimensions(data, mime):
    try:
        if mime == "image/png" and len(data) >= 24:
            return struct.unpack(">II", data[16:24])
        if mime == "image/gif" and len(data) >= 10:
            return struct.unpack("<HH", data[6:10])
        if mime == "image/bmp" and len(data) >= 26:
            width, height = struct.unpack("<ii", data[18:26])
            return abs(width), abs(height)
        if mime == "image/jpeg":
            return _jpeg_dimensions(data)
        if mime == "image/webp":
            return _webp_dimensions(data)
    except Exception:
        pass
    return 0, 0


def _fmt_bytes(n):
    n = int(n or 0)
    if n < 1024:
        return f"{n} B"
    value = float(n)
    for unit in ("KiB", "MiB", "GiB", "TiB"):
        value /= 1024.0
        if value < 1024.0 or unit == "TiB":
            if value >= 10.0:
                text = f"{value:.0f}"
            else:
                text = f"{value:.1f}".rstrip("0").rstrip(".")
            return f"{text} {unit}"
    return f"{n} B"


def _clean_preview(text, limit=180):
    clean = " ".join(str(text or "").split())
    if len(clean) <= limit:
        return clean
    return clean[:limit - 1].rstrip() + "…"


def _clipboard_prune(con, now):
    now = int(now)
    if CLIP_TRASH_AGE_DAYS > 0:
        trash_cutoff = now - CLIP_TRASH_AGE_DAYS * 86400
        con.execute(
            "DELETE FROM clipboard WHERE trashed_at > 0 AND trashed_at < ?",
            (trash_cutoff,),
        )
    if CLIP_MAX_AGE_DAYS > 0:
        cutoff = now - CLIP_MAX_AGE_DAYS * 86400
        con.execute(
            "DELETE FROM clipboard WHERE trashed_at = 0 AND ts < ?", (cutoff,)
        )
    extra = con.execute(
        "SELECT id FROM clipboard WHERE trashed_at = 0 "
        "ORDER BY ts DESC, id DESC LIMIT -1 OFFSET ?",
        (CLIP_MAX_ENTRIES,),
    ).fetchall()
    if extra:
        con.executemany(
            "DELETE FROM clipboard WHERE id = ?",
            [(row[0],) for row in extra],
        )
    if CLIP_MAX_TOTAL_BYTES > 0:
        total = con.execute(
            "SELECT COALESCE(SUM(size), 0) FROM clipboard"
        ).fetchone()[0]
        if total > CLIP_MAX_TOTAL_BYTES:
            # keep active (newest first) before trash when enforcing the byte cap
            rows = con.execute(
                "SELECT id, size FROM clipboard "
                "ORDER BY CASE WHEN trashed_at = 0 THEN 0 ELSE 1 END, "
                "ts DESC, id DESC"
            ).fetchall()
            acc = 0
            drop = []
            for row_id, size in rows:
                acc += int(size or 0)
                if acc > CLIP_MAX_TOTAL_BYTES:
                    drop.append(row_id)
            if drop:
                con.executemany(
                    "DELETE FROM clipboard WHERE id = ?",
                    [(row_id,) for row_id in drop],
                )


def clip_store(data, kind_hint=None, ts=None, prune=True):
    """Store a clipboard payload. Returns {id, new, skipped}."""
    if data is None:
        return {"id": None, "new": False, "skipped": "empty"}
    if isinstance(data, str):
        data = data.encode("utf-8")
    if len(data) == 0:
        return {"id": None, "new": False, "skipped": "empty"}
    if len(data) > CLIP_MAX_ITEM_BYTES:
        return {"id": None, "new": False, "skipped": "too-large"}

    kind, mime = _classify(data, kind_hint)
    width = height = 0
    if kind == "text":
        text = data.decode("utf-8", "replace")
        blob = None
    else:
        text = None
        blob = sqlite3.Binary(data)
        width, height = _dimensions(data, mime)

    sha = hashlib.sha256(data).hexdigest()
    stamp = int(time.time() if ts is None else ts)
    con = _connect()
    try:
        row = con.execute(
            "SELECT id, ts FROM clipboard WHERE sha256 = ?", (sha,)
        ).fetchone()
        if row is not None:
            row_id, old_ts = row
            new_ts = max(stamp, int(old_ts or 0))
            con.execute(
                "UPDATE clipboard SET ts = ?, kind = ?, mime = ?, size = ?, "
                "text = ?, blob = ?, width = ?, height = ?, trashed_at = 0 "
                "WHERE id = ?",
                (new_ts, kind, mime, len(data), text, blob, width, height, row_id),
            )
            is_new = False
            result_id = row_id
        else:
            cur = con.execute(
                "INSERT INTO clipboard "
                "(ts, kind, mime, size, sha256, text, blob, width, height) "
                "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
                (stamp, kind, mime, len(data), sha, text, blob, width, height),
            )
            is_new = True
            result_id = cur.lastrowid
        if prune:
            _clipboard_prune(con, int(time.time()))
        con.commit()
        return {"id": result_id, "new": is_new, "skipped": None}
    finally:
        con.close()


def clipboard_prune():
    con = _connect()
    try:
        _clipboard_prune(con, int(time.time()))
        con.commit()
        count = con.execute("SELECT COUNT(*) FROM clipboard").fetchone()[0]
        return int(count)
    finally:
        con.close()


def clipboard_list(trash=False):
    con = _connect()
    try:
        _clipboard_prune(con, int(time.time()))
        con.commit()
        where = "trashed_at > 0" if trash else "trashed_at = 0"
        order = "trashed_at DESC, id DESC" if trash else "ts DESC, id DESC"
        rows = con.execute(
            "SELECT id, ts, kind, mime, size, text, width, height, trashed_at "
            f"FROM clipboard WHERE {where} ORDER BY {order}"
        ).fetchall()
    finally:
        con.close()
    entries = []
    for row in rows:
        row_id, ts, kind, mime, size, text, width, height, trashed_at = row
        size = int(size or 0)
        width = int(width or 0)
        height = int(height or 0)
        mime = mime or ("image/png" if kind == "image" else "text/plain")
        ext = MIME_EXT.get(mime.lower(), "bin")
        size_text = _fmt_bytes(size)
        if kind == "image":
            parts = [ext.upper()]
            if width > 0 and height > 0:
                parts.append(f"{width}×{height}")
            parts.append(size_text)
            label = " · ".join(parts)
            preview = label
            search = label + " " + ext + " " + mime
        else:
            value = text or ""
            preview = _clean_preview(value)
            label = preview if preview else "(empty)"
            search = value[:4000]
        entries.append({
            "id": int(row_id),
            "ts": int(ts or 0),
            "kind": kind,
            "mime": mime,
            "ext": ext,
            "size": size,
            "bytes": size_text,
            "width": width,
            "height": height,
            "label": label,
            "preview": preview,
            "search": search,
            "trashed": trashed_at > 0,
            "trashedAt": int(trashed_at or 0),
        })
    return entries


def clipboard_counts():
    con = _connect()
    try:
        _clipboard_prune(con, int(time.time()))
        con.commit()
        active = con.execute(
            "SELECT COUNT(*) FROM clipboard WHERE trashed_at = 0"
        ).fetchone()[0]
        trash = con.execute(
            "SELECT COUNT(*) FROM clipboard WHERE trashed_at > 0"
        ).fetchone()[0]
    finally:
        con.close()
    return int(active), int(trash)


def clip_get(row_id):
    con = _connect()
    try:
        row = con.execute(
            "SELECT kind, mime, text, blob FROM clipboard WHERE id = ?",
            (int(row_id),),
        ).fetchone()
    finally:
        con.close()
    if row is None:
        raise LookupError(f"clipboard entry {row_id} not found")
    kind, mime, text, blob = row
    if blob is not None:
        data = bytes(blob)
    else:
        data = (text or "").encode("utf-8")
    return kind or "text", mime or "text/plain", data


def clip_copy(row_id):
    kind, mime, data = clip_get(row_id)
    if kind == "image":
        cmd = ["wl-copy", "--type", mime]
    else:
        cmd = ["wl-copy"]
    subprocess.run(cmd, input=data, check=True)


def clip_delete(row_id):
    """Move an entry to trash (soft delete)."""
    con = _connect()
    try:
        con.execute(
            "UPDATE clipboard SET trashed_at = ? WHERE id = ? AND trashed_at = 0",
            (int(time.time()), int(row_id)),
        )
        con.commit()
    finally:
        con.close()


def clip_restore(row_id):
    """Restore a trashed entry and bring it back to the top of history."""
    con = _connect()
    try:
        con.execute(
            "UPDATE clipboard SET trashed_at = 0, ts = ? WHERE id = ?",
            (int(time.time()), int(row_id)),
        )
        con.commit()
    finally:
        con.close()


def clip_purge(row_id):
    con = _connect()
    try:
        con.execute("DELETE FROM clipboard WHERE id = ?", (int(row_id),))
        con.commit()
    finally:
        con.close()


def clip_empty_trash():
    con = _connect()
    try:
        cur = con.execute("DELETE FROM clipboard WHERE trashed_at > 0")
        con.commit()
        return int(cur.rowcount or 0)
    finally:
        con.close()


def clip_clear():
    con = _connect()
    try:
        con.execute("DELETE FROM clipboard")
        con.commit()
    finally:
        con.close()


def clipboard_import_cliphist():
    exe = shutil.which("cliphist")
    if not exe:
        raise RuntimeError("cliphist executable not found")
    listing = subprocess.run(
        [exe, "list"], capture_output=True, check=True
    ).stdout
    rows = []
    for raw in listing.split(b"\n"):
        if not raw:
            continue
        head, sep, body = raw.partition(b"\t")
        if not sep:
            continue
        try:
            old_id = int(head.decode("ascii").strip())
        except Exception:
            continue
        is_image = body.lstrip().startswith(b"[[ binary data")
        rows.append((old_id, is_image))
    rows.reverse()  # cliphist lists newest first; import oldest first
    base_ts = int(time.time()) - len(rows)
    imported = duplicates = failed = skipped = 0
    for idx, (old_id, is_image) in enumerate(rows):
        proc = subprocess.run(
            [exe, "decode", str(old_id)], capture_output=True
        )
        if proc.returncode != 0:
            failed += 1
            continue
        data = proc.stdout
        if not data:
            skipped += 1
            continue
        result = clip_store(
            data,
            kind_hint="image" if is_image else "text",
            ts=base_ts + idx,
            prune=False,
        )
        if result.get("skipped"):
            skipped += 1
        elif result.get("new"):
            imported += 1
        else:
            duplicates += 1
    count = clipboard_prune()
    return {
        "ok": True,
        "found": len(rows),
        "imported": imported,
        "duplicates": duplicates,
        "skipped": skipped,
        "failed": failed,
        "count": count,
    }


def clipboard_main(argv):
    sub = argv[0] if argv else "list"

    if sub == "store":
        hint = argv[1] if len(argv) > 1 else None
        data = sys.stdin.buffer.read(CLIP_MAX_ITEM_BYTES + 1)
        if len(data) > CLIP_MAX_ITEM_BYTES:
            sys.stderr.write("state.py: clipboard item too large\n")
            return 1
        clip_store(data, kind_hint=hint)
        return 0

    if sub == "list":
        trash = "--trash" in argv[1:] or "trash" in argv[1:]
        entries = clipboard_list(trash=trash)
        active_count, trash_count = clipboard_counts()
        sys.stdout.write(_encode({
            "ok": True,
            "entries": entries,
            "total": len(entries),
            "trash": trash,
            "activeCount": active_count,
            "trashCount": trash_count,
        }) + "\n")
        sys.stdout.flush()
        return 0

    if sub == "get":
        if len(argv) < 2:
            return 2
        try:
            kind, mime, data = clip_get(argv[1])
        except Exception as exc:
            sys.stderr.write(f"state.py: {exc}\n")
            return 1
        sys.stdout.buffer.write(data)
        sys.stdout.buffer.flush()
        return 0

    if sub == "copy":
        if len(argv) < 2:
            return 2
        try:
            clip_copy(argv[1])
        except Exception as exc:
            sys.stderr.write(f"state.py: clipboard copy failed: {exc}\n")
            return 1
        return 0

    if sub == "delete":
        if len(argv) < 2:
            return 2
        try:
            clip_delete(argv[1])
        except Exception as exc:
            sys.stderr.write(f"state.py: {exc}\n")
            return 1
        return 0

    if sub == "restore":
        if len(argv) < 2:
            return 2
        try:
            clip_restore(argv[1])
        except Exception as exc:
            sys.stderr.write(f"state.py: {exc}\n")
            return 1
        return 0

    if sub == "purge":
        if len(argv) < 2:
            return 2
        try:
            clip_purge(argv[1])
        except Exception as exc:
            sys.stderr.write(f"state.py: {exc}\n")
            return 1
        return 0

    if sub == "empty-trash":
        count = clip_empty_trash()
        sys.stdout.write(json.dumps({"ok": True, "removed": count}) + "\n")
        sys.stdout.flush()
        return 0

    if sub == "clear":
        clip_clear()
        return 0

    if sub == "prune":
        count = clipboard_prune()
        sys.stdout.write(json.dumps({"ok": True, "count": count}) + "\n")
        sys.stdout.flush()
        return 0

    if sub == "import-cliphist":
        try:
            summary = clipboard_import_cliphist()
        except Exception as exc:
            sys.stderr.write(f"state.py: {exc}\n")
            return 1
        sys.stdout.write(json.dumps(summary) + "\n")
        sys.stdout.flush()
        return 0

    sys.stderr.write(f"state.py: unknown clipboard command {sub}\n")
    return 2


def main(argv):
    cmd = argv[0] if argv else "keys"

    if cmd == "clipboard":
        return clipboard_main(argv[1:])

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
