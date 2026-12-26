#!/usr/bin/env bash
# mydots — install the Hyprland + Quickshell rice into the current user's $HOME.
# Backs up what it overwrites. Does not delete anything.
set -euo pipefail

REPO="$(cd "$(dirname "$0")" && pwd)"
CONF="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA_ROOT="${XDG_DATA_HOME:-$HOME/.local/share}"
DATA="$DATA_ROOT/mydots"
BIN="$HOME/.local/bin"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}"
BACKUP="$STATE/mydots-backups"
TS="$(date +%Y%m%d-%H%M%S)"

mkdir -p "$CONF" "$DATA" "$BIN" "$BACKUP"

BACKUP_FILE="$BACKUP/mydots-preinstall-$TS.tar.gz"
tar -czf "$BACKUP_FILE" -P --ignore-failed-read \
  "$HOME/.zshenv" "$CONF/hypr" "$CONF/kitty" "$CONF/quickshell" "$CONF/zsh" \
  "$DATA" "$BIN" 2>/dev/null || true
echo "Backup: $BACKUP_FILE"

cp -a "$REPO/home/.config/." "$CONF/"
cp -a "$REPO/home/.zshenv" "$HOME/.zshenv"
mkdir -p "$DATA" "$BIN"
cp -a "$REPO/home/.local/share/mydots/." "$DATA/"
cp -a "$REPO/home/.local/bin/." "$BIN/"

find "$DATA/bin" -maxdepth 1 -type f \( -name '*.sh' -o -name 'hypr-opacity' \) -exec chmod 755 {} +
find "$CONF/quickshell/mydots/scripts" -maxdepth 1 -name '*.py' -exec chmod 755 {} +

# Record exactly what was installed so uninstall can be targeted.
(
  cd "$REPO/home"
  find . -type f -o -type l | sed 's#^\./##' | sort
) >"$DATA/installed-files.txt"

echo
echo "Installed to:"
echo "  config : $CONF"
echo "  data   : $DATA"
echo "  bin    : $BIN"
echo
echo "Next:"
echo "  1. install the packages listed in README.md"
echo "  2. log out and back in (Hyprland autostarts Quickshell via hyprland.lua)"
echo
echo "Rollback: restore the tarball above, or run: bash $REPO/uninstall.sh --yes"
