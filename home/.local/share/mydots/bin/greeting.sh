#!/usr/bin/env bash
set -u
h=$(date +%H)
if [ "$h" -lt 12 ]; then g=Morning; elif [ "$h" -lt 18 ]; then g=Afternoon; else g=Evening; fi
printf 'Good %s, %s\n' "$g" "${USER:-user}"
