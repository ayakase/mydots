#!/usr/bin/env python3
"""maild.py — IMAP IDLE daemon for the mydots multi-account Gmail client.

Keeps one IDLE connection per account in ~/.config/mydots/mail-accounts.json,
stores recent inbox mail + extracted OTP codes in mydots.db, and pushes new
mail into the shell notification history. Near-instant new-mail delivery comes
from IMAP IDLE; a periodic pass refreshes flags/catches missed mail.

Single instance (flock). Spawned automatically by core/MailState.qml; can also
be run by hand for debugging.
"""
import fcntl
import imaplib
import os
import re
import signal
import socket
import ssl
import subprocess
import sys
import threading
import time
import traceback
from pathlib import Path

SCRIPTS_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPTS_DIR not in sys.path:
    sys.path.insert(0, SCRIPTS_DIR)

import mail_lib as ml  # noqa: E402

IMAP_HOST = os.environ.get("MYDOTS_MAIL_IMAP_HOST", "imap.gmail.com")
IMAP_PORT = int(os.environ.get("MYDOTS_MAIL_IMAP_PORT", "993"))
IDLE_SLICE = float(os.environ.get("MYDOTS_MAIL_IDLE_SLICE", "5"))
FLAGS_REFRESH_EVERY = float(os.environ.get("MYDOTS_MAIL_FLAGS_REFRESH", "60"))
MAX_NOTIFY_PER_BATCH = 6
LOG_MAX_BYTES = 300 * 1024
QS_CONFIG = os.environ.get("MYDOTS_QS_CONFIG", "mydots")
LOCK_PATH = ml.STATE_DIR / "maild.lock"
LOG_PATH = ml.STATE_DIR / "maild.log"
PID_PATH = ml.STATE_DIR / "maild.pid"

_stop = threading.Event()
_log_lock = threading.Lock()
_notify_lock = threading.Lock()


def log(message):
    line = time.strftime("%Y-%m-%d %H:%M:%S ") + str(message).replace("\n", " ")[:1200] + "\n"
    with _log_lock:
        try:
            if LOG_PATH.exists() and LOG_PATH.stat().st_size > LOG_MAX_BYTES:
                old = LOG_PATH.with_suffix(".log.1")
                try:
                    old.unlink()
                except OSError:
                    pass
                LOG_PATH.rename(old)
            with open(LOG_PATH, "a", encoding="utf-8") as fh:
                fh.write(line)
        except OSError:
            pass


def _short(text, limit):
    s = " ".join(str(text or "").split())
    return s if len(s) <= limit else s[: limit - 1].rstrip() + "…"


def _run_quiet(cmd, timeout=8):
    try:
        subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                       timeout=timeout, check=False)
    except Exception:
        pass


def ping_shell():
    _run_quiet(["qs", "-c", QS_CONFIG, "ipc", "call", "mail", "event"], timeout=5)


def add_notification(label, email, item):
    """Append a new-mail entry to the shell notification history."""
    subject = item.get("subject") or "(no subject)"
    otp = item.get("otp") or ""
    who = item.get("sender_name") or item.get("sender") or ""
    snippet = item.get("snippet") or ""
    summary = f"OTP {otp} · {subject}" if otp else subject
    body = who + ((" — " + snippet) if snippet else "")
    payload = {
        "ts": int(item.get("received_at") or time.time()),
        "app": "Mail · " + str(label or email),
        "icon": "",
        "summary": _short(summary, 180),
        "body": _short(body, 500),
        "critical": bool(otp),
    }
    script = str(Path(SCRIPTS_DIR) / "notifications.py")
    with _notify_lock:
        try:
            subprocess.run(["python3", script, "add", __import__("json").dumps(payload)],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                           timeout=8, check=False)
        except Exception:
            pass


def _response_int(conn, name):
    try:
        typ, data = conn.response(name)
        if data and data[0] is not None:
            return int(data[0])
    except Exception:
        pass
    return 0


def _parse_flags(flag_bytes):
    return b"\\Seen" not in (flag_bytes or b"")


def fetch_meta(conn, uids):
    """Fetch flags + headers for a list of UIDs in one round trip."""
    out = {}
    if not uids:
        return out
    seq = ",".join(str(int(u)) for u in uids)
    typ, data = conn.uid(
        "FETCH", seq,
        "(UID FLAGS RFC822.SIZE INTERNALDATE "
        "BODY.PEEK[HEADER.FIELDS (FROM SUBJECT DATE MESSAGE-ID)])",
    )
    if typ != "OK":
        raise imaplib.IMAP4.error(f"FETCH metadata failed: {typ}")
    for item in data or []:
        if not isinstance(item, tuple) or len(item) < 2:
            continue
        meta, header_raw = item[0], item[1]
        if not isinstance(meta, (bytes, bytearray)):
            meta = str(meta).encode("utf-8", "replace")
        m_uid = re.search(rb"\bUID (\d+)", meta)
        if not m_uid:
            continue
        uid = int(m_uid.group(1))
        flags = re.search(rb"\bFLAGS \(([^)]*)\)", meta)
        unread = _parse_flags(flags.group(1) if flags else b"")
        size_m = re.search(rb"RFC822\.SIZE (\d+)", meta)
        size = int(size_m.group(1)) if size_m else 0
        idate_m = re.search(rb'INTERNALDATE "([^"]+)"', meta)
        internal = ml.parse_internaldate(idate_m.group(1).decode("ascii", "replace")) \
            if idate_m else 0
        headers = ml.parse_headers(bytes(header_raw))
        received_at = ml.parse_date(headers.get("date"), internal) or int(time.time())
        out[uid] = {
            "uid": uid,
            "unread": bool(unread),
            "size": size,
            "received_at": received_at,
            "message_id": headers.get("message_id", ""),
            "sender": headers.get("sender", ""),
            "sender_name": headers.get("sender_name", ""),
            "subject": headers.get("subject", ""),
        }
    return out


def fetch_body(conn, uid, size=0):
    try:
        if size and size > ml.MAX_BODY_FETCH:
            typ, data = conn.uid(
                "FETCH", str(int(uid)),
                f"(BODY.PEEK[TEXT]<0.{ml.MAX_BODY_FETCH}>)",
            )
        else:
            typ, data = conn.uid("FETCH", str(int(uid)), "(BODY.PEEK[])")
    except Exception as exc:
        log(f"body fetch failed uid={uid}: {exc}")
        return ""
    if typ != "OK":
        return ""
    raw = b""
    for item in data or []:
        if isinstance(item, tuple) and len(item) > 1 and isinstance(item[1], (bytes, bytearray)):
            raw = bytes(item[1])
            break
    if not raw:
        return ""
    return ml.extract_body(raw)


def store_message(con, account, uidvalidity, meta, body, fresh):
    """Insert a message; returns (row_id, was_new)."""
    subject = meta.get("subject", "")
    snippet = ml.make_snippet(body, subject)
    otp = ml.extract_otp(subject, body)
    now = int(time.time())
    cur = con.execute(
        "INSERT OR IGNORE INTO mail_messages"
        " (account, uid, uidvalidity, message_id, sender, sender_name, subject,"
        "  snippet, body, otp, received_at, unread, fresh, created_at)"
        " VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
        (
            account, int(meta["uid"]), int(uidvalidity),
            str(meta.get("message_id") or "")[:500],
            str(meta.get("sender") or "")[:500],
            str(meta.get("sender_name") or "")[:500],
            str(subject)[:1000],
            snippet, body, otp,
            int(meta.get("received_at") or now),
            1 if meta.get("unread") else 0,
            1 if fresh else 0,
            now,
        ),
    )
    con.commit()
    return cur.lastrowid, cur.rowcount > 0


def refresh_flags(con, conn, account, uidvalidity):
    """Sync unread flags for the recent stored messages; returns True if changed."""
    rows = con.execute(
        "SELECT uid, unread FROM mail_messages"
        " WHERE account = ? AND uidvalidity = ?"
        " ORDER BY received_at DESC, id DESC LIMIT 70",
        (account, int(uidvalidity)),
    ).fetchall()
    if not rows:
        return False
    wanted = {int(r["uid"]): int(r["unread"]) for r in rows}
    uids = list(wanted.keys())
    changed = False
    for i in range(0, len(uids), 60):
        chunk = uids[i:i + 60]
        typ, data = conn.uid("FETCH", ",".join(str(u) for u in chunk), "(UID FLAGS)")
        if typ != "OK":
            continue
        for item in data or []:
            if isinstance(item, tuple):
                raw = item[0]
            else:
                raw = item
            if isinstance(raw, str):
                raw = raw.encode("utf-8", "replace")
            if not isinstance(raw, (bytes, bytearray)):
                continue
            m = re.search(rb"\bUID (\d+)\b.*?\bFLAGS \(([^)]*)\)", raw)
            if not m:
                continue
            uid = int(m.group(1))
            if uid not in wanted:
                continue
            unread = 1 if _parse_flags(m.group(2)) else 0
            if wanted[uid] != unread:
                con.execute(
                    "UPDATE mail_messages SET unread = ?,"
                    " fresh = CASE WHEN ? = 0 THEN 0 ELSE fresh END"
                    " WHERE account = ? AND uidvalidity = ? AND uid = ?",
                    (unread, unread, account, int(uidvalidity), uid),
                )
                wanted[uid] = unread
                changed = True
    if changed:
        con.commit()
    return changed


def fetch_uids_after(conn, last_uid):
    typ, data = conn.uid("SEARCH", f"UID {int(last_uid) + 1}:*")
    if typ != "OK":
        return []
    raw = data[0] if data else b""
    if isinstance(raw, str):
        raw = raw.encode("ascii", "replace")
    out = []
    for token in (raw or b"").split():
        try:
            uid = int(token)
        except ValueError:
            continue
        if uid > int(last_uid):
            out.append(uid)
    out.sort()
    return out


def sync_new(con, conn, account, label, email_addr, uidvalidity, last_uid,
             fresh, notify):
    """Fetch UIDs greater than last_uid; returns (new_last_uid, added_items)."""
    new_uids = fetch_uids_after(conn, last_uid)
    if not new_uids:
        return last_uid, []
    # Cap a huge backlog on reconnect: keep the most recent 40.
    if len(new_uids) > 40:
        new_uids = new_uids[-40:]
    metas = fetch_meta(conn, new_uids)
    added = []
    max_uid = last_uid
    for uid in new_uids:
        max_uid = max(max_uid, uid)
        meta = metas.get(uid)
        if not meta:
            continue
        body = fetch_body(conn, uid, meta.get("size", 0))
        row_id, was_new = store_message(con, account, uidvalidity, meta, body, fresh)
        if was_new:
            otp = ml.extract_otp(meta.get("subject", ""), body)
            added.append({
                "id": row_id,
                "uid": uid,
                "subject": meta.get("subject", ""),
                "sender": meta.get("sender", ""),
                "sender_name": meta.get("sender_name", ""),
                "snippet": ml.make_snippet(body, meta.get("subject", "")),
                "otp": otp,
                "received_at": meta.get("received_at", 0),
            })
    if max_uid != last_uid:
        con.execute(
            "UPDATE mail_accounts_state SET last_uid = ? WHERE account = ?",
            (int(max_uid), account),
        )
        con.commit()
    if notify and added:
        for item in added[-MAX_NOTIFY_PER_BATCH:]:
            add_notification(label, email_addr, item)
        ping_shell()
        log(f"{email_addr}: {len(added)} new mail(s)")
    return max_uid, added


def initial_sync(con, conn, account, label, email_addr, uidvalidity):
    """Baseline sync: last INITIAL_SYNC_COUNT inbox messages, no notifications."""
    typ, data = conn.uid("SEARCH", "ALL")
    all_uids = []
    if typ == "OK" and data:
        raw = data[0] or b""
        if isinstance(raw, str):
            raw = raw.encode("ascii", "replace")
        for token in raw.split():
            try:
                all_uids.append(int(token))
            except ValueError:
                pass
    all_uids.sort()
    target = all_uids[-ml.INITIAL_SYNC_COUNT:]
    if target:
        metas = fetch_meta(conn, target)
        for uid in target:
            meta = metas.get(uid)
            if not meta:
                continue
            body = fetch_body(conn, uid, meta.get("size", 0))
            store_message(con, account, uidvalidity, meta, body, fresh=False)
    last_uid = all_uids[-1] if all_uids else 0
    con.execute(
        "UPDATE mail_accounts_state SET uidvalidity = ?, last_uid = ?,"
        " initialized = 1 WHERE account = ?",
        (int(uidvalidity), int(last_uid), account),
    )
    con.commit()
    ml.prune_account(con, account)
    log(f"{email_addr}: initial sync {len(target)} message(s), last_uid={last_uid}")


def account_worker(acc):
    email_addr = acc["email"]
    label = acc.get("label") or email_addr.split("@")[0]
    backoff = 2.0
    while not _stop.is_set():
        con = ml.connect()
        ml.ensure_account_state(con, email_addr)
        ml.update_state(con, email_addr, status="connecting", error="")
        conn = None
        try:
            conn = imaplib.IMAP4_SSL(IMAP_HOST, IMAP_PORT, timeout=120)
            typ, data = conn.login(email_addr, acc["password"])
            if typ != "OK":
                raise imaplib.IMAP4.error(f"login failed: {data}")
            typ, data = conn.select("INBOX", readonly=False)
            if typ != "OK":
                raise imaplib.IMAP4.error(f"select INBOX failed: {data}")
            uidvalidity = _response_int(conn, "UIDVALIDITY") or 1
            state = con.execute(
                "SELECT uidvalidity, last_uid, initialized FROM mail_accounts_state"
                " WHERE account = ?",
                (email_addr,),
            ).fetchone()
            prev_uidvalidity = int(state["uidvalidity"] or 0) if state else 0
            prev_last_uid = int(state["last_uid"] or 0) if state else 0
            initialized = bool(state["initialized"]) if state else False
            if prev_uidvalidity and prev_uidvalidity != uidvalidity:
                log(f"{email_addr}: UIDVALIDITY changed {prev_uidvalidity} -> {uidvalidity}; resetting")
                con.execute("DELETE FROM mail_messages WHERE account = ?", (email_addr,))
                con.execute(
                    "UPDATE mail_accounts_state SET uidvalidity = ?, last_uid = 0,"
                    " initialized = 0 WHERE account = ?",
                    (uidvalidity, email_addr),
                )
                con.commit()
                prev_last_uid = 0
                initialized = False
            initial = not initialized
            if initial:
                initial_sync(con, conn, email_addr, label, email_addr, uidvalidity)
            else:
                sync_new(con, conn, email_addr, label, email_addr, uidvalidity,
                         prev_last_uid, fresh=True, notify=True)
                refresh_flags(con, conn, email_addr, uidvalidity)
            backoff = 2.0
            last_flags = 0.0
            log(f"{email_addr}: connected, entering IDLE")

            while not _stop.is_set():
                ml.update_state(con, email_addr, status="idling", error="",
                                last_sync=int(time.time()))
                # Gmail can batch IDLE updates by ~20s, so use short IDLE
                # slices and check for new UIDs right after each slice. The
                # server push still wakes us immediately when it does arrive.
                with conn.idle(duration=IDLE_SLICE) as idler:
                    for typ, data in idler:
                        if _stop.is_set():
                            break
                        if typ in ("EXISTS", "RECENT"):
                            break
                if _stop.is_set():
                    break
                try:
                    state_row = con.execute(
                        "SELECT last_uid FROM mail_accounts_state WHERE account = ?",
                        (email_addr,),
                    ).fetchone()
                    last_uid = int(state_row["last_uid"] or 0) if state_row else 0
                    new_last, added = sync_new(
                        con, conn, email_addr, label, email_addr, uidvalidity,
                        last_uid, fresh=True, notify=True,
                    )
                    now_mono = time.monotonic()
                    if added or now_mono - last_flags >= FLAGS_REFRESH_EVERY:
                        flags_changed = refresh_flags(con, conn, email_addr, uidvalidity)
                        last_flags = now_mono
                        if flags_changed and not added:
                            ping_shell()
                    ml.update_state(con, email_addr, status="idling", error="",
                                    last_sync=int(time.time()))
                except imaplib.IMAP4.abort:
                    raise
                except Exception as exc:
                    log(f"{email_addr}: post-IDLE sync error: {exc} | {traceback.format_exc().strip().replace(chr(10), ' <- ')}")
                    raise
        except (imaplib.IMAP4.error, imaplib.IMAP4.abort) as exc:
            msg = _short(str(exc), 220)
            lower = msg.lower()
            auth_fail = ("authenticationfailed" in lower or "invalid credentials" in lower
                         or "login failed" in lower)
            if auth_fail:
                log(f"{email_addr}: AUTH error: {msg}")
                try:
                    ml.update_state(con, email_addr, status="auth_error",
                                    error="login failed — check App Password", last_sync=0)
                except Exception:
                    pass
                if _stop.wait(300):
                    break
            else:
                log(f"{email_addr}: IMAP error: {msg}")
                try:
                    ml.update_state(con, email_addr, status="error", error=msg)
                except Exception:
                    pass
                if _stop.wait(backoff):
                    break
                backoff = min(60.0, backoff * 2)
        except (OSError, ssl.SSLError, socket.timeout) as exc:
            msg = _short(str(exc) or exc.__class__.__name__, 200)
            log(f"{email_addr}: network error: {msg}")
            try:
                ml.update_state(con, email_addr, status="offline", error=msg)
            except Exception:
                pass
            if _stop.wait(backoff):
                break
            backoff = min(60.0, backoff * 2)
        except Exception as exc:
            msg = _short(f"{exc.__class__.__name__}: {exc}", 200)
            log(f"{email_addr}: worker error: {msg} | {traceback.format_exc().strip().replace(chr(10), ' <- ')}")
            try:
                ml.update_state(con, email_addr, status="error", error=msg)
            except Exception:
                pass
            if _stop.wait(backoff):
                break
            backoff = min(60.0, backoff * 2)
        finally:
            if conn is not None:
                try:
                    conn.logout()
                except Exception:
                    try:
                        conn.shutdown()
                    except Exception:
                        pass
            try:
                con.close()
            except Exception:
                pass


def main():
    ml.STATE_DIR.mkdir(parents=True, exist_ok=True)
    lock_fd = open(LOCK_PATH, "w")
    try:
        fcntl.flock(lock_fd.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        log("another maild is already running; exiting")
        return 75
    lock_fd.write(str(os.getpid()))
    lock_fd.flush()
    try:
        PID_PATH.write_text(str(os.getpid()))
    except OSError:
        pass

    def on_signal(signum, frame):
        _stop.set()

    signal.signal(signal.SIGTERM, on_signal)
    signal.signal(signal.SIGINT, on_signal)

    try:
        accounts = ml.load_accounts()
    except Exception as exc:
        log(f"account config error: {exc}")
        accounts = []
    if not ml.CONFIG_PATH.exists():
        log(f"no accounts file at {ml.CONFIG_PATH}")
    con = ml.connect()
    ml.ensure_schema(con)
    known = {a["email"] for a in accounts}
    for a in accounts:
        ml.ensure_account_state(con, a["email"])
    # Drop stale rows from removed accounts so summaries stay consistent.
    try:
        stored = {r["account"] for r in con.execute(
            "SELECT DISTINCT account FROM mail_messages").fetchall()}
        for stale in stored - known:
            con.execute("DELETE FROM mail_messages WHERE account = ?", (stale,))
        states = {r["account"] for r in con.execute(
            "SELECT account FROM mail_accounts_state").fetchall()}
        for stale in states - known:
            con.execute("DELETE FROM mail_accounts_state WHERE account = ?", (stale,))
        con.commit()
    except Exception:
        pass
    con.close()

    log(f"maild starting pid={os.getpid()} accounts={len(accounts)}")
    threads = []
    for a in accounts:
        t = threading.Thread(target=account_worker, args=(a,), daemon=True,
                             name="mail-" + a["email"])
        t.start()
        threads.append(t)

    parent_check = os.environ.get("MYDOTS_MAIL_PARENT_CHECK") == "1"
    parent_pid = os.getppid() if parent_check else 0
    try:
        while not _stop.wait(1.0):
            if parent_check and os.getppid() != parent_pid:
                log("parent process exited; stopping")
                _stop.set()
                break
    finally:
        _stop.set()
        try:
            PID_PATH.unlink()
        except OSError:
            pass
        log("maild stopped")
    return 0


if __name__ == "__main__":
    sys.exit(main())
