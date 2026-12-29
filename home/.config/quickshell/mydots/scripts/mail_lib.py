#!/usr/bin/env python3
"""mail_lib.py — shared helpers for the mydots Gmail IMAP client.

State lives in mydots.db (tables mail_messages, mail_accounts_state). Account
credentials live outside the repo at ~/.config/mydots/mail-accounts.json
(chmod 600) as {"accounts": [{"email", "password", "label"?}, ...]}.
"""
import email
import email.policy
import email.utils
import json
import os
import re
import sqlite3
import time
from datetime import datetime, timezone
from email.header import decode_header, make_header
from email.parser import BytesHeaderParser
from html.parser import HTMLParser
from pathlib import Path

HOME = Path.home()
XDG_STATE = Path(os.environ.get("XDG_STATE_HOME") or str(HOME / ".local" / "state"))
STATE_DIR = Path(os.environ.get("MYDOTS_STATE") or str(XDG_STATE / "mydots"))
DB_PATH = STATE_DIR / "mydots.db"
CONFIG_PATH = Path(os.environ.get("MYDOTS_MAIL_CONFIG")
                   or str(HOME / ".config" / "mydots" / "mail-accounts.json"))
SCRIPTS_DIR = Path(__file__).resolve().parent

MAX_KEEP_PER_ACCOUNT = 80
INITIAL_SYNC_COUNT = 25
MAX_BODY_FETCH = 262144
MAX_BODY_STORE = 6000
SNIPPET_LEN = 220

SCHEMA = (
    "CREATE TABLE IF NOT EXISTS mail_messages ("
    " id INTEGER PRIMARY KEY AUTOINCREMENT,"
    " account TEXT NOT NULL,"
    " uid INTEGER NOT NULL,"
    " uidvalidity INTEGER NOT NULL DEFAULT 0,"
    " message_id TEXT NOT NULL DEFAULT '',"
    " sender TEXT NOT NULL DEFAULT '',"
    " sender_name TEXT NOT NULL DEFAULT '',"
    " subject TEXT NOT NULL DEFAULT '',"
    " snippet TEXT NOT NULL DEFAULT '',"
    " body TEXT NOT NULL DEFAULT '',"
    " otp TEXT NOT NULL DEFAULT '',"
    " received_at INTEGER NOT NULL DEFAULT 0,"
    " unread INTEGER NOT NULL DEFAULT 1,"
    " fresh INTEGER NOT NULL DEFAULT 0,"
    " created_at INTEGER NOT NULL DEFAULT 0,"
    " UNIQUE(account, uidvalidity, uid)"
    ")",
    "CREATE INDEX IF NOT EXISTS mail_messages_recent"
    " ON mail_messages(received_at DESC, id DESC)",
    "CREATE TABLE IF NOT EXISTS mail_accounts_state ("
    " account TEXT PRIMARY KEY,"
    " uidvalidity INTEGER NOT NULL DEFAULT 0,"
    " last_uid INTEGER NOT NULL DEFAULT 0,"
    " initialized INTEGER NOT NULL DEFAULT 0,"
    " status TEXT NOT NULL DEFAULT 'starting',"
    " error TEXT NOT NULL DEFAULT '',"
    " last_sync INTEGER NOT NULL DEFAULT 0,"
    " updated_at INTEGER NOT NULL DEFAULT 0"
    ")",
)


def connect():
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    con = sqlite3.connect(str(DB_PATH), timeout=8.0)
    con.row_factory = sqlite3.Row
    con.execute("PRAGMA busy_timeout = 8000")
    con.execute("PRAGMA journal_mode = WAL")
    con.execute("PRAGMA synchronous = NORMAL")
    return con


def ensure_schema(con=None):
    own = con is None
    if own:
        con = connect()
    for sql in SCHEMA:
        con.execute(sql)
    # Forward-compat for state DBs created before a column was added.
    state_cols = {row[1] for row in con.execute("PRAGMA table_info(mail_accounts_state)")}
    if "initialized" not in state_cols:
        con.execute("ALTER TABLE mail_accounts_state"
                    " ADD COLUMN initialized INTEGER NOT NULL DEFAULT 0")
    if own:
        con.commit()
        con.close()


def load_accounts():
    """Read account list from the private credentials file."""
    try:
        raw = json.loads(CONFIG_PATH.read_text())
    except FileNotFoundError:
        return []
    except Exception as exc:
        raise ValueError(f"invalid accounts file: {exc}")
    items = raw.get("accounts") if isinstance(raw, dict) else raw
    out = []
    seen = set()
    for it in items or []:
        if not isinstance(it, dict):
            continue
        addr = str(it.get("email") or "").strip().lower()
        password = str(it.get("password") or "").replace(" ", "")
        if not addr or "@" not in addr or not password:
            continue
        if it.get("enabled") is False:
            continue
        if addr in seen:
            continue
        seen.add(addr)
        label = str(it.get("label") or addr.split("@")[0])
        out.append({"email": addr, "password": password, "label": label})
    return out


def account_labels():
    try:
        return {a["email"]: a["label"] for a in load_accounts()}
    except Exception:
        return {}


def ensure_account_state(con, account, uidvalidity=None):
    now = int(time.time())
    row = con.execute(
        "SELECT account FROM mail_accounts_state WHERE account = ?", (account,)
    ).fetchone()
    if row is None:
        con.execute(
            "INSERT OR IGNORE INTO mail_accounts_state"
            " (account, uidvalidity, last_uid, initialized, status, error, last_sync, updated_at)"
            " VALUES (?, ?, 0, 0, 'connecting', '', 0, ?)",
            (account, int(uidvalidity or 0), now),
        )
        con.commit()


def update_state(con, account, **fields):
    if not fields:
        return
    ensure_account_state(con, account)
    fields["updated_at"] = int(time.time())
    keys = list(fields.keys())
    cols = ", ".join(f"{k} = ?" for k in keys)
    vals = [fields[k] for k in keys]
    vals.append(account)
    con.execute(f"UPDATE mail_accounts_state SET {cols} WHERE account = ?", vals)
    con.commit()


def row_to_item(row, labels=None):
    label = (labels or {}).get(row["account"], row["account"])
    return {
        "id": row["id"],
        "account": row["account"],
        "label": label,
        "sender": row["sender"],
        "sender_name": row["sender_name"],
        "subject": row["subject"],
        "snippet": row["snippet"],
        "otp": row["otp"],
        "received_at": row["received_at"],
        "unread": bool(row["unread"]),
        "fresh": bool(row["fresh"]),
        "message_id": row["message_id"],
    }


def prune_account(con, account):
    con.execute(
        "DELETE FROM mail_messages WHERE account = ? AND id NOT IN ("
        " SELECT id FROM mail_messages WHERE account = ?"
        " ORDER BY received_at DESC, id DESC LIMIT ?)",
        (account, account, MAX_KEEP_PER_ACCOUNT),
    )
    con.commit()


# ── header / body parsing ───────────────────────────────────────────────

_HEADER_PARSER = BytesHeaderParser(policy=email.policy.default)


def decode_header_value(value):
    if value is None:
        return ""
    if isinstance(value, bytes):
        value = value.decode("utf-8", errors="replace")
    s = str(value).strip()
    if "=?" not in s:
        return s
    try:
        return str(make_header(decode_header(s)))
    except Exception:
        return s


def parse_headers(raw):
    try:
        msg = _HEADER_PARSER.parsebytes(raw or b"")
    except Exception:
        return {"subject": "", "sender": "", "sender_name": "",
                "date": "", "message_id": ""}
    def get(name):
        try:
            return decode_header_value(msg.get(name) or "")
        except Exception:
            return ""
    from_raw = get("From")
    name, addr = email.utils.parseaddr(from_raw)
    if not addr:
        addr = from_raw
    return {
        "subject": get("Subject"),
        "sender": addr,
        "sender_name": name or addr,
        "date": get("Date"),
        "message_id": get("Message-ID"),
    }


class _HTMLText(HTMLParser):
    SKIP = {"script", "style", "head", "title"}
    BREAK = {"br", "p", "div", "tr", "li", "h1", "h2", "h3", "h4", "td",
             "table", "section", "article", "header", "footer"}

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.parts = []
        self.skip = 0

    def handle_starttag(self, tag, attrs):
        if tag in self.SKIP:
            self.skip += 1
        elif tag in self.BREAK:
            self.parts.append("\n")

    def handle_endtag(self, tag):
        if tag in self.SKIP:
            if self.skip > 0:
                self.skip -= 1
        elif tag in self.BREAK:
            self.parts.append("\n")

    def handle_data(self, data):
        if self.skip == 0:
            self.parts.append(data)


def html_to_text(value):
    parser = _HTMLText()
    try:
        parser.feed(value)
        parser.close()
    except Exception:
        pass
    return "".join(parser.parts)


def clean_text(value):
    s = str(value or "")
    s = s.replace("\r\n", "\n").replace("\r", "\n").replace("\x00", "")
    s = re.sub(r"[ \t\f\v]+", " ", s)
    s = re.sub(r" *\n *", "\n", s)
    s = re.sub(r"\n{3,}", "\n\n", s)
    return s.strip()


def _looks_like_css(text):
    head = str(text or "")[:1500]
    return head.count("{") >= 2 and head.count("}") >= 2 and head.count(";") >= 4


def _strip_css_rules(text):
    out = str(text or "")
    prev = None
    while out != prev:
        prev = out
        out = re.sub(r"[^{}\n]{0,300}\{[^{}]{0,500}\}", " ", out)
    return out


def extract_body(raw):
    texts = []
    htmls = []
    try:
        msg = email.message_from_bytes(raw or b"", policy=email.policy.default)
        for part in msg.walk():
            if part.is_multipart():
                continue
            disp = str(part.get_content_disposition() or "").lower()
            if disp == "attachment":
                continue
            ctype = part.get_content_type()
            if ctype not in ("text/plain", "text/html"):
                continue
            content = None
            try:
                payload = part.get_payload(decode=True)
                if payload is not None:
                    charset = part.get_content_charset() or "utf-8"
                    try:
                        content = payload.decode(charset, errors="replace")
                    except LookupError:
                        content = payload.decode("utf-8", errors="replace")
            except Exception:
                content = None
            if content is None:
                try:
                    content = str(part.get_payload())
                except Exception:
                    content = ""
            if ctype == "text/plain":
                texts.append(content)
            else:
                htmls.append(content)
    except Exception:
        try:
            texts.append((raw or b"").decode("utf-8", errors="replace"))
        except Exception:
            pass
    body = clean_text("\n".join(texts)) if texts else clean_text(html_to_text("\n".join(htmls)))
    if _looks_like_css(body):
        stripped = clean_text(_strip_css_rules(body))
        if stripped:
            body = stripped
    return body[:MAX_BODY_STORE]


def make_snippet(body, subject=""):
    s = re.sub(r"\s+", " ", str(body or "")).strip()
    s = re.sub(r"^\s*(?:hi|hello|hey|dear|chào|xin chào)\s*[,!:]\s*", "", s, flags=re.I)
    s = s[:SNIPPET_LEN].strip()
    if not s:
        s = str(subject or "")[:SNIPPET_LEN]
    return s


def parse_date(value, fallback=0):
    try:
        dt = email.utils.parsedate_to_datetime(str(value))
        if dt is not None:
            if dt.tzinfo is None:
                dt = dt.replace(tzinfo=timezone.utc)
            return int(dt.timestamp())
    except Exception:
        pass
    return int(fallback or 0)


def parse_internaldate(value):
    try:
        return int(datetime.strptime(str(value).strip(), "%d-%b-%Y %H:%M:%S %z").timestamp())
    except Exception:
        return 0


# ── OTP extraction ──────────────────────────────────────────────────────

_OTP_KEYWORDS = re.compile(
    r"(?i)(?:\botp\b|one[-\s]?time|\bverification\b|\bverify\b|\bpasscode\b"
    r"|security\s+code|login\s+code|sign[-\s]?in\s+code|access\s+code"
    r"|confirmation\s+code|your\s+code|code\s+(?:is|:)|\bpin\b"
    r"|mã\s+(?:xác\s*minh|xác\s*thực|xác\s*nhận|otp|đăng\s*nhập)"
    r"|ma\s*xac\s*minh|mã\s+otp|kích\s*hoạt|kich\s*hoat|xác\s*minh)"
)
_CANDIDATE = re.compile(r"(?<![A-Za-z0-9#])(?:[Gg]-)?(\d{4,8})(?![A-Za-z0-9])")
_SPLIT6 = re.compile(r"(?<![A-Za-z0-9#])(\d{3})[ -](\d{3})(?![A-Za-z0-9])")


def extract_otp(subject, body):
    best_digits = ""
    best_score = 0
    sources = [("subject", str(subject or "")), ("body", str(body or "")[:5000])]
    for where, text in sources:
        if not text:
            continue
        candidates = []
        for m in _CANDIDATE.finditer(text):
            candidates.append((m.group(1), m.start(), m.end()))
        for m in _SPLIT6.finditer(text):
            candidates.append((m.group(1) + m.group(2), m.start(), m.end()))
        for digits, start, end in candidates:
            if len(digits) == 4 and 1900 <= int(digits) <= 2099:
                continue
            window = text[max(0, start - 80):min(len(text), end + 80)]
            if not _OTP_KEYWORDS.search(window):
                continue
            score = 3
            before = text[max(0, start - 40):start]
            if re.search(r"(?i)(?:is|:|=|code|mã|otp|pin)\s*$", before):
                score += 2
            if where == "subject":
                score += 1
            if len(digits) == 6:
                score += 2
            elif len(digits) in (4, 8):
                score += 1
            if score > best_score:
                best_score = score
                best_digits = digits
    return best_digits if best_score >= 4 else ""
