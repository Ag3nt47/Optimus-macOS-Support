#!/bin/sh
# macOS counterpart of Optimus's Windows drive optimization (TRIM/defrag) review.
#
# macOS runs TRIM itself on Apple SSDs and APFS needs no defragmentation, so
# there is nothing to "optimize". This reports what Windows' optimizer would
# check: TRIM support, SMART status and APFS free space. Read-only; it never
# enables TRIM (trimforce) or runs First Aid.
set -eu
. "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/lib.sh"
require_macos

printf 'macOS storage health (read-only)\n\n'
for disk in $(diskutil list internal physical 2>/dev/null | awk '/^\/dev\/disk/ {print $1}'); do
    info=$(diskutil info "$disk" 2>/dev/null || true)
    name=$(printf '%s\n' "$info" | sed -n 's/^ *Device \/ Media Name: *//p')
    smart=$(printf '%s\n' "$info" | sed -n 's/^ *SMART Status: *//p')
    solid=$(printf '%s\n' "$info" | sed -n 's/^ *Solid State: *//p')
    printf '%s  %s\n' "$disk" "${name:-unknown}"
    printf '  Solid state : %s\n' "${solid:-unknown}"
    case "$smart" in
        Verified) printf '  SMART       : Verified\n' ;;
        '') printf '  SMART       : not reported for this drive\n' ;;
        *) printf '  SMART       : %s  <-- back up this drive and have it checked\n' "$smart" ;;
    esac
done
TRIM=$(system_profiler SPNVMeDataType SPSerialATADataType 2>/dev/null | sed -n 's/^ *TRIM Support: *//p' | sort -u | tr '\n' ' ')
printf '\nTRIM support : %s\n' "${TRIM:-not reported}"
printf '%s\n' '  (Apple SSDs use TRIM automatically. Third-party SSDs may need "sudo trimforce enable"; Optimus never runs it.)'
printf '\nAPFS containers\n'
diskutil apfs list 2>/dev/null | awk '
    /^\+-- Container disk/ { c = $3 }
    /Capacity Ceiling/ { size = $0; sub(/.*: */, "", size) }
    /Capacity Not Allocated/ { free = $0; sub(/.*: */, "", free); printf "  %s  free %s of %s\n", c, free, size }
'
