#!/usr/bin/env bash
# Start awww on THIS Wayland display and set the frozen wallpaper.
set -u
DATA="${MYDOTS_DATA:-$(cd "$(dirname "$0")/.." && pwd)}"
CONF="${MYDOTS_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}}"
STATE="${MYDOTS_STATE:-${XDG_STATE_HOME:-$HOME/.local/state}/mydots}"
RUNTIME="${MYDOTS_RUNTIME:-${XDG_RUNTIME_DIR:-/tmp}/mydots}"
PIDS="$RUNTIME/pids"
LOG="$STATE/session.log"
mkdir -p "$PIDS" "$STATE"

if ! awww query >/dev/null 2>&1; then
  echo "[$(date +%H:%M:%S)] starting awww-daemon for $WAYLAND_DISPLAY" >>"$LOG"
  nohup awww-daemon --format xrgb >>"$LOG" 2>&1 &
  echo $! >"$PIDS/awww.pid"
fi

for _ in $(seq 1 40); do
  awww query >/dev/null 2>&1 && break
  sleep 0.1
done

WALL="$DATA/assets/wallpaper.jpg"
# wallpaper selection lives in mydots.db (via scripts/wallpapers.py state)
SAVED="$(python3 "$CONF/quickshell/mydots/scripts/wallpapers.py" state 2>/dev/null | python3 -c 'import json,sys
try:
    print(json.load(sys.stdin).get("path") or "")
except Exception:
    pass' 2>/dev/null || true)"
[ -n "$SAVED" ] && [ -r "$SAVED" ] && WALL="$SAVED"

awww img "$WALL" \
  --resize crop \
  --transition-type grow \
  --transition-duration 1 >>"$LOG" 2>&1 || true
