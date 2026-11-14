#!/bin/sh
# macOS counterpart of Safe-Stop-Optimus.ps1.
# Asks the running Optimus window to stop new work and exit after active
# operations save their outcomes. Nothing is killed, no installer is cancelled
# and no administrator prompt is requested. Exit 0 acknowledges the request
# only; it does not claim every operation has already finished.
set -eu
. "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/lib.sh"
require_macos

EXECUTABLE=
while [ "$#" -gt 0 ]; do
    case "$1" in
        --executable) [ "$#" -ge 2 ] || { printf '%s\n' '--executable needs a path.' >&2; exit 2; }; EXECUTABLE=$2; shift 2 ;;
        --help|-h) printf '%s\n' 'Usage: safe-stop-optimus.sh [--executable /path/to/Optimus]'; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
done
OPTIMUS=$(find_optimus "$EXECUTABLE") || exit 2
status=0
"$OPTIMUS" --safe-stop >/dev/null || status=$?
if [ "$status" -eq 0 ]; then
    printf '%s\n' 'Optimus accepted the safe-stop request. Active work is finishing and will be saved.'
else
    printf '%s\n' 'No compatible Optimus window accepted the request. Nothing was stopped.' >&2
fi
exit "$status"
