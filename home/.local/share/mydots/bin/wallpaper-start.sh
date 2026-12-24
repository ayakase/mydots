#!/usr/bin/env bash
# Start awww on THIS Wayland display and set the frozen wallpaper.
set -u
DATA="${MYDOTS_DATA:-$(cd "$(dirname "$0")/.." && pwd)}"
CONF="${MYDOTS_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}}"
STATE="${MYDOTS_STATE:-${XDG_STATE_HOME:-$HOME/.local/state}/mydots}"
PIDS="$STATE/pids"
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
if [ -r "$STATE/wallpaper.json" ]; then
  SAVED="$(python3 - "$STATE/wallpaper.json" <<'PY'
import json, sys
try:
    data = json.load(open(sys.argv[1]))
    print(data.get("path") or "")
except Exception:
    pass
PY
)"
  [ -n "$SAVED" ] && [ -r "$SAVED" ] && WALL="$SAVED"
fi

awww img "$WALL" \
  --resize crop \
  --transition-type grow \
  --transition-duration 1 >>"$LOG" 2>&1 || true
