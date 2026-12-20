#!/usr/bin/env bash
# Minimal battery readout.
set -u
bat=$(find /sys/class/power_supply -maxdepth 1 -type d -name 'BAT*' 2>/dev/null | head -n1)
[ -n "$bat" ] || { printf '%s\n' "No battery"; exit 0; }
cap=$(cat "$bat/capacity" 2>/dev/null || echo "?")
state=$(cat "$bat/status" 2>/dev/null || echo "Unknown")
case "$state" in
  Charging) icon="󰂄" ;;
  Full)     icon="󰁹" ;;
  Discharging) icon="󰁿" ;;
  *)        icon="󰂑" ;;
esac
printf '%s %s%%\n' "$icon" "$cap"
