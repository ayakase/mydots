#!/usr/bin/env bash
# Remove only the files installed by install.sh, after backing them up.
# Usage: ./uninstall.sh --yes
set -euo pipefail

if [ "${1:-}" != "--yes" ]; then
  echo "This removes installed mydots files. Run with --yes to confirm." >&2
  exit 1
fi

CONF="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA_ROOT="${XDG_DATA_HOME:-$HOME/.local/share}"
DATA="$DATA_ROOT/mydots"
BIN="$HOME/.local/bin"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}"
BACKUP="$STATE/mydots-backups"
TS="$(date +%Y%m%d-%H%M%S)"
MANIFEST="$DATA/installed-files.txt"

if [ ! -f "$MANIFEST" ]; then
  echo "Manifest not found: $MANIFEST" >&2
  echo "Nothing was removed." >&2
  exit 1
fi

mkdir -p "$BACKUP"
BACKUP_FILE="$BACKUP/mydots-preuninstall-$TS.tar.gz"
tar -czf "$BACKUP_FILE" -P --ignore-failed-read \
  "$HOME/.zshenv" "$CONF/hypr" "$CONF/kitty" "$CONF/quickshell" "$CONF/zsh" \
  "$DATA" "$BIN" 2>/dev/null || true
echo "Backup: $BACKUP_FILE"

count=0
while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  case "$rel" in
    .zshenv) target="$HOME/.zshenv" ;;
    .config/*) target="$CONF/${rel#.config/}" ;;
    .local/share/mydots/*) target="$DATA/${rel#.local/share/mydots/}" ;;
    .local/bin/*) target="$BIN/${rel#.local/bin/}" ;;
    *) continue ;;
  esac
  if [ -e "$target" ] || [ -L "$target" ]; then
    rm -f "$target"
    count=$((count + 1))
  fi
done <"$MANIFEST"

rm -f "$MANIFEST"
find "$CONF" "$DATA" -depth -type d -empty -delete 2>/dev/null || true
echo "Removed $count installed file(s)."
echo "Backup is available at: $BACKUP_FILE"
