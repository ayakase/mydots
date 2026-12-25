#!/usr/bin/env bash
# Stop only the daemons recorded by session-start.sh (never touches the live session).
set -u
DATA="${MYDOTS_DATA:-$(cd "$(dirname "$0")/.." && pwd)}"
CONF="${MYDOTS_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}}"
STATE="${MYDOTS_STATE:-${XDG_STATE_HOME:-$HOME/.local/state}/mydots}"
RUNTIME="${MYDOTS_RUNTIME:-${XDG_RUNTIME_DIR:-/tmp}/mydots}"
PIDS="$RUNTIME/pids"
LOG="$STATE/session.log"

for f in "$PIDS"/*.pid; do
  [ -f "$f" ] || continue
  pid=$(cat "$f" 2>/dev/null || true)
  [ -n "${pid:-}" ] || continue
  if kill -0 "$pid" 2>/dev/null; then
    echo "[$(date +%H:%M:%S)] stop $(basename "$f" .pid) pid=$pid" >>"$LOG"
    kill "$pid" 2>/dev/null || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do
      kill -0 "$pid" 2>/dev/null || break
      sleep 0.1
    done
    kill -9 "$pid" 2>/dev/null || true
  fi
  : >"$f"
done

# Anything from this tree that escaped the pidfiles (e.g. cava manager).
pkill -f "$DATA/bin/cava.py" 2>/dev/null || true
pkill -f "qs -c mydots" 2>/dev/null || true
echo "[$(date +%H:%M:%S)] session-stop done" >>"$LOG"
