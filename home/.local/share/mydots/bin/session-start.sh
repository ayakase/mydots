#!/usr/bin/env bash
# Start the static rice's session daemons. Called from hyprland.start.
# Every long-lived process gets a pidfile under run/pids so teardown can stop
# exactly what this session started.
set -u

DATA="${MYDOTS_DATA:-$(cd "$(dirname "$0")/.." && pwd)}"
CONF="${MYDOTS_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}}"
export MYDOTS_DATA="$DATA"
export MYDOTS_CONFIG="$CONF"
STATE="${MYDOTS_STATE:-${XDG_STATE_HOME:-$HOME/.local/state}/mydots}"
RUNTIME="${MYDOTS_RUNTIME:-${XDG_RUNTIME_DIR:-/tmp}/mydots}"
export MYDOTS_STATE="$STATE" MYDOTS_RUNTIME="$RUNTIME"
PIDS="$RUNTIME/pids"
LOG="$STATE/session.log"
mkdir -p "$PIDS" "$STATE"
: >"$LOG"

# Everything started below (Quickshell included) inherits this directory.
# Launching apps from the shell must not drop them into the config/repo dir.
cd "$HOME" || true

log() { printf '[%s] %s\n' "$(date +%H:%M:%S)" "$*" >>"$LOG"; }

start_bg() {
  local name="$1"
  shift
  log "start $name: $*"
  nohup "$@" >>"$LOG" 2>&1 &
  printf '%s\n' "$!" >"$PIDS/$name.pid"
}

# Make portals and other D-Bus activated services see this compositor.
# No --systemd: never import these values into the user's systemd manager.
dbus-update-activation-environment --verbose \
  WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP \
  XDG_SESSION_TYPE XDG_RUNTIME_DIR >>"$LOG" 2>&1 || true

# Wallpaper (starts its own awww daemon for this Wayland display)
bash "$DATA/bin/wallpaper-start.sh" >>"$LOG" 2>&1

# Bar
start_bg quickshell qs -c mydots

# Notifications are served by Quickshell (mydots/Notifications.qml).

# Clipboard history (text + images) into mydots.db, plus persistence
CLIP_STATE="$CONF/quickshell/mydots/scripts/state.py"
if [ -r "$CLIP_STATE" ]; then
  start_bg clipboard-text wl-paste --type text --watch python3 "$CLIP_STATE" clipboard store text
  start_bg clipboard-image wl-paste --type image --watch python3 "$CLIP_STATE" clipboard store image
fi
start_bg clip-persist wl-clip-persist --clipboard regular

# Cava daemon used by the bar's visualiser (single manager, many clients).
if command -v cava >/dev/null 2>&1 && [ -r "$CONF/quickshell/mydots/scripts/cava.py" ]; then
  start_bg cava python3 "$CONF/quickshell/mydots/scripts/cava.py" manager --bars 32 --range 15
fi

# Idle / night light. In parallel-test mode hypridle is skipped because its
# suspend listener is system-wide (it would suspend the live session too).
if [ "${MYDOTS_TEST:-0}" = "1" ]; then
  log "test mode: skipping hypridle (avoid system-wide suspend)"
else
  start_bg hypridle hypridle -c "$CONF/hypr/hypridle.conf"
fi
start_bg hyprsunset hyprsunset

# Policy agent, network / bluetooth / removable media applets
start_bg polkit /usr/lib/hyprpolkitagent/hyprpolkitagent
start_bg nm-applet nm-applet --indicator
start_bg blueman-applet blueman-applet
start_bg udiskie udiskie --no-automount --smart-tray

hyprctl setcursor Bibata-Modern-Ice 24
log "session-start done"
