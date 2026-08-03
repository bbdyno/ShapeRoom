#!/bin/sh
set -eu

require_booted=false
if [ "${1:-}" = "--require-booted" ]; then require_booted=true; fi
command -v xcrun >/dev/null 2>&1 || exit 3
devices=$(xcrun simctl list devices available 2>/dev/null) || exit 3
if [ "$require_booted" = true ]; then
    line=$(printf '%s\n' "$devices" | awk '/iPhone/ && /Booted/ && /\([0-9A-F-]+\)/ { print; exit }')
else
    line=$(printf '%s\n' "$devices" | awk '/iPhone/ && /\([0-9A-F-]+\)/ { print; exit }')
fi
[ -n "${line:-}" ] || exit 3
udid=$(printf '%s\n' "$line" | sed -E 's/.*\(([0-9A-F-]+)\).*/\1/')
case "$udid" in *-*-*-*-*) printf 'name=%s udid=%s\n' "$line" "$udid" ;; *) exit 3 ;; esac
