#!/usr/bin/env bash
set -u
p=$(playerctl -l 2>/dev/null | head -n1)
[ -n "$p" ] || exit 0
playerctl -p "$p" metadata --format '{{artist}} — {{title}}' 2>/dev/null || true
