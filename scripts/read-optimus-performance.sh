#!/bin/sh
# macOS counterpart of Read-OptimusPerformance.ps1.
# Saves Optimus's read-only health and performance checks to a JSON report.
# No cleanup, repair, installer, preference change or elevation is started.
set -eu
. "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/lib.sh"
require_macos

EXECUTABLE= ; OUTPUT=
while [ "$#" -gt 0 ]; do
    case "$1" in
        --executable) [ "$#" -ge 2 ] || exit 2; EXECUTABLE=$2; shift 2 ;;
        --output) [ "$#" -ge 2 ] || exit 2; OUTPUT=$2; shift 2 ;;
        --help|-h) printf '%s\n' 'Usage: read-optimus-performance.sh [--executable PATH] [--output DIRECTORY]'; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
done
OPTIMUS=$(find_optimus "$EXECUTABLE") || exit 2
REPORTS=$(new_report_dir OptimusPerformanceChecks "$OUTPUT") || exit 2
status=0
"$OPTIMUS" --toolkit check --output "$REPORTS" >/dev/null || status=$?
set -- "$REPORTS"/toolkit-check-*.json
if [ "$#" -ne 1 ] || [ ! -f "$1" ]; then
    printf '%s\n' 'Optimus performance check: no unique diagnostic report was returned.' >&2
    exit 2
fi
if ! grep -q '"read_only": true' "$1" || ! grep -q '"maintenance_actions_executed": 0' "$1"; then
    printf '%s\n' 'Optimus performance check: the diagnostic receipt is not a read-only report.' >&2
    exit 2
fi
printf 'Read-only performance report: %s\n' "$1"
exit "$status"
