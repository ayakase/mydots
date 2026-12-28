#!/usr/bin/env python3
"""bar-config.py — read/write bar.json for the customizable top bar.

The schema is owned by core/BarConfig.qml; this helper only:
  get           print the current bar.json (or {} when missing/unreadable)
  apply <json>  validate it is a JSON object and atomically replace bar.json
"""
import json
import os
import sys
import tempfile
from pathlib import Path

HOME = Path.home()
CONF_DIR = Path(os.environ.get("XDG_CONFIG_HOME") or str(HOME / ".config")) / "quickshell" / "mydots"
BAR_PATH = CONF_DIR / "bar.json"


def cmd_get():
    try:
        text = BAR_PATH.read_text(encoding="utf-8")
    except OSError:
        text = "{}"
    sys.stdout.write(text)
    if text and not text.endswith("\n"):
        sys.stdout.write("\n")


def cmd_apply(raw):
    try:
        data = json.loads(raw)
    except Exception as exc:
        return {"ok": False, "error": f"invalid json: {exc}"}
    if not isinstance(data, dict):
        return {"ok": False, "error": "bar config must be a JSON object"}
    if not isinstance(data.get("variants"), dict) or not data["variants"]:
        return {"ok": False, "error": "bar config needs at least one variant"}
    CONF_DIR.mkdir(parents=True, exist_ok=True)
    payload = json.dumps(data, ensure_ascii=False, indent=2) + "\n"
    fd, tmp = tempfile.mkstemp(prefix=".bar.json.", suffix=".tmp", dir=str(CONF_DIR))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(payload)
            handle.flush()
            os.fsync(handle.fileno())
        os.replace(tmp, BAR_PATH)
    except Exception as exc:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        return {"ok": False, "error": str(exc)}
    return {"ok": True, "path": str(BAR_PATH)}


def main():
    args = sys.argv[1:]
    cmd = args[0] if args else "get"
    if cmd == "get":
        cmd_get()
        return 0
    if cmd == "apply":
        if len(args) < 2:
            payload = {"ok": False, "error": "missing json"}
        else:
            payload = cmd_apply(args[1])
        print(json.dumps(payload, ensure_ascii=False))
        return 0 if payload.get("ok") else 1
    payload = {"ok": False, "error": f"unknown command {cmd}"}
    print(json.dumps(payload, ensure_ascii=False))
    return 1


if __name__ == "__main__":
    sys.exit(main())
