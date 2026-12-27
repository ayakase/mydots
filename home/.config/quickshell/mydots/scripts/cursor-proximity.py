#!/usr/bin/env python3
"""cursor-proximity.py — stream how close the pointer is to the right screen edge.

Polls Hyprland's IPC socket at ~30 Hz and prints a value in [0, 1]:
  1.0  pointer at the right edge of the focused monitor
  0.0  pointer at least one third of the monitor width away (or farther)

Values are printed only when they change meaningfully, so the QML side stays
idle when the pointer is away from the right edge.
"""
import json
import os
import socket
import sys
import time

POLL = 1.0 / 30.0
MONITOR_REFRESH = 2.0
RIGHT_FRACTION = 1.0 / 3.0
EPSILON = 0.004

runtime = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE") or ""


def find_socket():
    global sig
    if not sig:
        root = os.path.join(runtime, "hypr")
        try:
            candidates = [
                os.path.join(root, name, ".socket.sock")
                for name in os.listdir(root)
                if os.path.exists(os.path.join(root, name, ".socket.sock"))
            ]
        except OSError:
            candidates = []
        if not candidates:
            return ""
        candidates.sort(key=lambda p: os.path.getmtime(p), reverse=True)
        sig = candidates[0]
        return sig
    path = os.path.join(runtime, "hypr", sig, ".socket.sock")
    return path if os.path.exists(path) else ""


def query(path, payload):
    sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    sock.settimeout(0.25)
    try:
        sock.connect(path)
        sock.sendall(payload + b"\n")
        chunks = []
        while True:
            try:
                chunk = sock.recv(65536)
            except socket.timeout:
                break
            if not chunk:
                break
            chunks.append(chunk)
        return b"".join(chunks).decode("utf-8", "replace")
    finally:
        sock.close()


def get_cursor(path):
    text = query(path, b"[[BATCH]]cursorpos").strip()
    if "," not in text:
        return None
    left, _, right = text.partition(",")
    try:
        return float(left.strip()), float(right.strip())
    except ValueError:
        return None


def get_monitors(path):
    try:
        data = json.loads(query(path, b"j/monitors"))
    except Exception:
        return []
    out = []
    if not isinstance(data, list):
        return out
    for m in data:
        if not isinstance(m, dict):
            continue
        try:
            scale = float(m.get("scale") or 1.0)
            if scale <= 0:
                scale = 1.0
            out.append({
                "name": str(m.get("name") or ""),
                "x": float(m.get("x") or 0),
                "width": float(m.get("width") or 0) / scale,
                "focused": bool(m.get("focused")),
            })
        except (TypeError, ValueError):
            continue
    return out


def main():
    path = find_socket()
    monitors = []
    last_monitor_refresh = 0.0
    last_printed = None
    printed_zero = False

    while True:
        if not path:
            path = find_socket()
            if not path:
                if not printed_zero:
                    print("0.0000", flush=True)
                    last_printed = 0.0
                    printed_zero = True
                time.sleep(0.5)
                continue

        now = time.monotonic()
        if not monitors or now - last_monitor_refresh >= MONITOR_REFRESH:
            monitors = get_monitors(path)
            last_monitor_refresh = now

        pos = get_cursor(path)
        if pos is None:
            time.sleep(0.2)
            path = find_socket()
            continue

        cx, _cy = pos
        value = 0.0
        chosen = None
        for m in monitors:
            if m["width"] <= 0:
                continue
            if m["x"] <= cx <= m["x"] + m["width"]:
                if chosen is None or m["focused"]:
                    chosen = m
                    if m["focused"]:
                        break
        if chosen is None:
            for m in monitors:
                if m["focused"]:
                    chosen = m
                    break
        if chosen is not None and chosen["width"] > 0:
            right = chosen["x"] + chosen["width"]
            span = chosen["width"] * RIGHT_FRACTION
            distance = right - cx
            if 0 <= distance <= span:
                value = 1.0 - distance / span
            elif distance < 0:
                value = 1.0
            else:
                value = 0.0
        value = max(0.0, min(1.0, value))

        if last_printed is None or abs(value - last_printed) >= EPSILON:
            print(f"{value:.4f}", flush=True)
            last_printed = value
        printed_zero = value == 0.0

        time.sleep(POLL)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        sys.exit(0)
