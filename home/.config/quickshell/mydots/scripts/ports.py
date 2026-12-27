#!/usr/bin/env python3
"""ports.py — listening port manager for the Quickshell bar/panel.

  ports.py [list]        JSON snapshot of listening TCP + bound UDP sockets
  ports.py kill <pid>... stop the process(es) owning a socket: SIGTERM,
                         escalate to SIGKILL after a short grace period

Uses `ss -H -tulpn` (iproute2). Sockets owned by another user have no pid
and are reported with pid=null; the UI disables kill for those.
"""
import json
import os
import re
import signal
import subprocess
import sys
import time
from datetime import datetime

PROC_RE = re.compile(r'\("([^"]*)",pid=(\d+)')
WILDCARD = {"*", "::", "0.0.0.0", "0:0:0:0:0:0:0:0"}


def load_ports():
    try:
        out = subprocess.run(
            ["ss", "-H", "-tulpn"],
            capture_output=True,
            text=True,
            timeout=3,
        ).stdout
    except FileNotFoundError:
        return None, "ss not found (iproute2)"
    except Exception as exc:
        return None, f"ss failed: {exc}"

    groups = {}
    order = []
    for raw in out.splitlines():
        line = raw.strip()
        if not line:
            continue
        parts = line.split()
        if len(parts) < 6:
            continue
        proto = parts[0].lower()
        if proto not in ("tcp", "udp"):
            continue
        local = parts[4]
        if ":" not in local:
            continue
        addr, port_text = local.rsplit(":", 1)
        if not port_text.isdigit():
            continue
        port = int(port_text)
        addr = addr.strip("[]")
        if addr.startswith("[") and addr.endswith("]"):
            addr = addr[1:-1]

        procs = PROC_RE.findall(" ".join(parts[6:]))
        name = procs[0][0] if procs else ""
        pids = sorted({int(pid) for _, pid in procs})
        pid = pids[0] if pids else None

        key = (proto, port, pid, name)
        if key not in groups:
            groups[key] = {
                "proto": proto,
                "port": port,
                "name": name,
                "pid": pid,
                "pids": pids,
                "addrs": [],
            }
            order.append(key)
        if addr not in groups[key]["addrs"]:
            groups[key]["addrs"].append(addr)
        if pids and groups[key]["pids"] != pids:
            merged = sorted(set(groups[key]["pids"]) | set(pids))
            groups[key]["pids"] = merged
            groups[key]["pid"] = merged[0]

    ports = []
    for key in order:
        g = groups[key]
        ports.append({
            "proto": g["proto"],
            "port": g["port"],
            "name": g["name"],
            "pid": g["pid"],
            "pids": g["pids"],
            "addr": ", ".join(g["addrs"]),
            "addrs": g["addrs"],
        })

    proto_order = {"tcp": 0, "udp": 1}
    ports.sort(key=lambda p: (proto_order.get(p["proto"], 2), p["port"],
                              p["name"], p["pid"] or 0))
    tcp = sum(1 for p in ports if p["proto"] == "tcp")
    udp = sum(1 for p in ports if p["proto"] == "udp")
    return {"ports": ports, "tcp": tcp, "udp": udp}, None


def list_payload():
    data, error = load_ports()
    updated = datetime.now().strftime("%H:%M:%S")
    if error:
        return {"ok": False, "error": error, "ports": [], "tcp": 0, "udp": 0,
                "updated": updated}
    payload = {"ok": True, "updated": updated}
    payload.update(data)
    return payload


def proc_name(pid):
    try:
        with open(f"/proc/{pid}/comm", encoding="utf-8", errors="ignore") as f:
            return f.read().strip()
    except OSError:
        return ""


def present(pid):
    try:
        with open(f"/proc/{pid}/stat", encoding="utf-8", errors="ignore") as f:
            stat = f.read()
        state = stat.rsplit(")", 1)[1].split()[0]
        if state == "Z":
            return False
    except (OSError, IndexError):
        return False
    try:
        os.kill(pid, 0)
        return True
    except ProcessLookupError:
        return False
    except PermissionError:
        return True


def kill_payload(argv):
    pids = []
    for raw in argv:
        try:
            pid = int(raw)
        except ValueError:
            continue
        if pid > 1 and pid not in pids and pid != os.getpid():
            pids.append(pid)
    if not pids:
        return {"ok": False, "error": "no valid pid", "message": "no valid pid"}

    names = {pid: proc_name(pid) for pid in pids}
    notes = {}
    errors = []
    term = []
    for pid in pids:
        if not present(pid):
            notes[pid] = ("already exited", None)
            continue
        try:
            os.kill(pid, signal.SIGTERM)
            term.append(pid)
        except ProcessLookupError:
            notes[pid] = ("already exited", None)
        except PermissionError:
            errors.append(f"permission denied for {names[pid] or 'process'} (pid {pid})")
            notes[pid] = ("denied", None)
        except OSError as exc:
            errors.append(f"pid {pid}: {exc}")

    # give graceful shutdown a moment, then force anything still running
    deadline = time.monotonic() + 1.2
    while term and time.monotonic() < deadline:
        term = [pid for pid in term if present(pid)]
        if not term:
            break
        time.sleep(0.05)

    forced = list(term)
    for pid in forced:
        try:
            os.kill(pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        except PermissionError:
            errors.append(f"permission denied for {names[pid] or 'process'} (pid {pid})")
    if forced:
        time.sleep(0.08)
    for pid in pids:
        if pid in notes:
            continue
        name = names[pid] or "process"
        if pid in forced:
            if present(pid):
                errors.append(f"could not stop {name} (pid {pid})")
                notes[pid] = ("still running", None)
            else:
                notes[pid] = (f"force-killed {name} (pid {pid})", "SIGKILL")
        else:
            notes[pid] = (f"stopped {name} (pid {pid})", "SIGTERM")

    parts = []
    for pid in pids:
        if notes.get(pid, (None,))[0]:
            parts.append(notes[pid][0])
    message = "; ".join(parts) if parts else "diagnostics unavailable"
    if errors:
        error = "; ".join(errors)
        return {"ok": False, "error": error, "message": message + " · " + error,
                "killed": [pid for pid, (_, sig) in notes.items() if sig]}
    return {"ok": True, "message": message,
            "killed": [pid for pid, (_, sig) in notes.items() if sig]}


def main():
    args = sys.argv[1:]
    if args and args[0] == "kill":
        payload = kill_payload(args[1:])
    else:
        payload = list_payload()
    print(json.dumps(payload, ensure_ascii=False))
    return 0 if payload.get("ok") else 1


if __name__ == "__main__":
    sys.exit(main())
