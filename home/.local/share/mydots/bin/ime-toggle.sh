#!/usr/bin/env bash
# Step fcitx5 input method (next/prev) and show the mode picker dialog.
set -u
dir="${1:-next}"
step=1
[ "$dir" = "prev" ] && step=-1
methods=(keyboard-us bamboo mozc)
n=${#methods[@]}
runtime="${MYDOTS_RUNTIME:-${XDG_RUNTIME_DIR:-/tmp}/mydots}"
state="$runtime/ime-mode"
idx=""
[ -r "$state" ] && idx="$(cat "$state" 2>/dev/null || true)"
if ! [[ "$idx" =~ ^[0-9]+$ ]] || [ "$idx" -ge "$n" ]; then
  cur="$(fcitx5-remote -n 2>/dev/null || true)"
  idx=0
  for i in "${!methods[@]}"; do
    if [ "${methods[$i]}" = "$cur" ]; then
      idx="$i"
      break
    fi
  done
fi
idx=$(( (idx + step + n) % n ))
mkdir -p "$runtime" 2>/dev/null || true
printf '%s\n' "$idx" >"$state" 2>/dev/null || true
next="${methods[$idx]}"
fcitx5-remote -s "$next" >/dev/null 2>&1 || true
qs -c mydots ipc call ime display "$next" >/dev/null 2>&1 || true
