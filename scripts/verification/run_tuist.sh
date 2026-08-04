#!/bin/sh
set -eu

if command -v tuist >/dev/null 2>&1; then
    exec tuist "$@"
fi

if command -v mise >/dev/null 2>&1; then
    tuist_root=$(CDPATH= cd /private/tmp && mise where tuist@4.203.1 2>/dev/null) || {
        printf '%s\n' 'Tuist 4.203.1 is not installed. Run `mise install tuist@4.203.1`.' >&2
        exit 3
    }
    exec "$tuist_root/tuist" "$@"
fi

printf '%s\n' 'Tuist is unavailable. Install Tuist 4.203.1.' >&2
exit 3
