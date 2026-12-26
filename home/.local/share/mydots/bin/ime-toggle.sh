#!/usr/bin/env bash
# Toggle fcitx5 input method and show the IME dialog with the new method.
set -u
fcitx5-remote -t || exit 0
im="$(fcitx5-remote -n 2>/dev/null || true)"
[ -n "$im" ] || im="unknown"
qs -c mydots ipc call ime display "$im" >/dev/null 2>&1 || true
