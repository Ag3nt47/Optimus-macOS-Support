#!/bin/sh
# macOS counterpart of Continue-OptimusUpdates.ps1 / Continue-OptimusUpdates.bat.
# Continues only the app updates you already approved in Optimus (Homebrew,
# Apple Software Update offers, the optional Mac App Store provider), skipping
# individual bad offers. It never enables an updater, uninstalls apps, cleans
# files or kills installers. Exit 0 means the eligible queue drained, not that
# every offer installed: read the report.
set -eu
. "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/lib.sh"
require_macos

EXECUTABLE= ; OUTPUT=
while [ "$#" -gt 0 ]; do
    case "$1" in
        --executable) [ "$#" -ge 2 ] || exit 2; EXECUTABLE=$2; shift 2 ;;
        --output) [ "$#" -ge 2 ] || exit 2; OUTPUT=$2; shift 2 ;;
        --help|-h) printf '%s\n' 'Usage: continue-optimus-updates.sh [--executable PATH] [--output DIRECTORY]'; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
done
OPTIMUS=$(find_optimus "$EXECUTABLE") || exit 2
REPORTS=$(new_report_dir OptimusUpdateContinuation "$OUTPUT") || exit 2
printf 'Live and final JSON reports: %s\n' "$REPORTS"
status=0
"$OPTIMUS" --continue-updates --output "$REPORTS" || status=$?
LATEST=$(ls -t "$REPORTS"/continue-updates-*.json 2>/dev/null | head -n 1 || true)
if [ -n "$LATEST" ]; then
    printf 'Final report: %s\n' "$LATEST"
else
    printf '%s\n' 'No update report was created. Another maintenance run may still own the updater; try again when it finishes.' >&2
fi
exit "$status"
