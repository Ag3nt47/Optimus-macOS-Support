#!/bin/sh
# macOS counterpart of Check-OptimusDriveBuffers.ps1.
# Read-only: reports available space on each mounted local volume against a
# 1-2 GiB target, and any shortfall. APFS volumes in one container share free
# space, so each container is reported once. Nothing is cleaned or reserved.
set -eu
. "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/lib.sh"
require_macos

TARGET_GIB=2
JSON=0
while [ "$#" -gt 0 ]; do
    case "$1" in
        --target-gib)
            [ "$#" -ge 2 ] || exit 2
            case "$2" in 1|1.0|1.5|2|2.0) TARGET_GIB=$2 ;; *) printf '%s\n' 'Choose a target of 1, 1.5 or 2 GiB.' >&2; exit 2 ;; esac
            shift 2 ;;
        --json) JSON=1; shift ;;
        --help|-h) printf '%s\n' 'Usage: check-optimus-drive-space.sh [--target-gib 1|1.5|2] [--json]'; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
done
TARGET_KIB=$(awk -v g="$TARGET_GIB" 'BEGIN { printf "%d", g * 1024 * 1024 }')

# df -k -l: local file systems only, sizes in KiB. Skip read-only system,
# VM, preboot, update and recovery volumes, and duplicate devices.
ROWS=$(df -k -l 2>/dev/null | awk -v target="$TARGET_KIB" '
    NR == 1 { next }
    {
        device = $1; avail = $4
        mount = $0; sub(/^([^ ]+ +){8}/, "", mount)
        if (device !~ /^\/dev\//) next
        if (mount ~ /^\/System\/Volumes\/(VM|Preboot|Update|xarts|iSCPreboot|Hardware)/) next
        if (mount == "/" && seen_root) next
        container = device; sub(/s[0-9]+(s[0-9]+)?$/, "", container)
        if (container in seen) next
        seen[container] = 1
        if (mount == "/") seen_root = 1
        short = target - avail; if (short < 0) short = 0
        printf "%s|%s|%d|%d\n", mount, device, avail, short
    }')
if [ "$JSON" -eq 1 ]; then
    printf '{"schema":1,"target_kib":%s,"volumes":[' "$TARGET_KIB"
    first=1
    printf '%s\n' "$ROWS" | while IFS='|' read -r mount device avail short; do
        [ -n "$mount" ] || continue
        [ "$first" -eq 1 ] || printf ','
        first=0
        esc=$(printf '%s' "$mount" | sed 's/\\/\\\\/g; s/"/\\"/g')
        printf '{"mount":"%s","device":"%s","available_kib":%s,"shortfall_kib":%s}' "$esc" "$device" "$avail" "$short"
    done
    printf ']}\n'
    exit 0
fi
printf 'Available-space target: %s GiB (a target, not a reservation)\n\n' "$TARGET_GIB"
printf '%-34s %-14s %12s %12s\n' 'Volume' 'Device' 'Available' 'Shortfall'
SHORT=0
printf '%s\n' "$ROWS" | {
    while IFS='|' read -r mount device avail short; do
        [ -n "$mount" ] || continue
        printf '%-34s %-14s %9s MiB %9s MiB\n' "$mount" "$device" "$((avail / 1024))" "$((short / 1024))"
    done
}
if printf '%s\n' "$ROWS" | awk -F'|' '$4 > 0 { found = 1 } END { exit found ? 0 : 1 }'; then
    printf '\n%s\n' 'At least one volume is below the target. Optimus cleanup can recover space; this check changed nothing.'
    SHORT=1
fi
exit "$SHORT"
