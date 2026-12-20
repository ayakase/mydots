#!/usr/bin/env bash
# Screenshots with grim + slurp + satty.
# In test mode output goes to XDG_STATE_HOME/mydots/screenshots, not ~/Pictures.
set -u
DATA="${MYDOTS_DATA:-$(cd "$(dirname "$0")/.." && pwd)}"
CONF="${MYDOTS_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}}"
STATE="${MYDOTS_STATE:-${XDG_STATE_HOME:-$HOME/.local/state}/mydots}"
mkdir -p "$STATE"

OUT="$HOME/Pictures"
if [ "${MYDOTS_TEST:-0}" = "1" ]; then
  OUT="$STATE/screenshots"
fi
mkdir -p "$OUT"
TARGET="$OUT/Screenshot-%Y%m%d-%H%M%S.png"

case "${1:-snip}" in
  snip)
    grim -g "$(slurp -d)" - | satty --filename - --output-filename "$TARGET"
    ;;
  freeze)
    grim - | satty --filename - --output-filename "$TARGET"
    ;;
  monitor)
    output=$(hyprctl monitors -j | jq -r '.[] | select(.focused == true) | .name' | head -n1)
    grim -o "${output:-eDP-2}" - | satty --filename - --output-filename "$TARGET"
    ;;
  full)
    grim - | satty --filename - --output-filename "$TARGET"
    ;;
  *)
    echo "usage: $0 {snip|freeze|monitor|full}" >&2
    exit 2
    ;;
esac
