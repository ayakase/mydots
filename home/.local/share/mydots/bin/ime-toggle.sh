#!/usr/bin/env bash
# Cycle fcitx5 input methods and show the mode picker dialog.
set -u
methods=(keyboard-us bamboo mozc)
cur="$(fcitx5-remote -n 2>/dev/null || true)"
next=""
for i in "${!methods[@]}"; do
  if [ "${methods[$i]}" = "$cur" ]; then
    next="${methods[$(( (i + 1) % ${#methods[@]} ))]}"
    break
  fi
done
[ -n "$next" ] || next="${methods[0]}"
fcitx5-remote -s "$next" || exit 0
qs -c mydots ipc call ime display "$next" >/dev/null 2>&1 || true
