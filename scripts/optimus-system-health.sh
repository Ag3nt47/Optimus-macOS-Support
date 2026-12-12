#!/bin/sh
# Optimus Mac health check: memory, swap, CPU hogs, battery, heat, backups,
# Spotlight and uptime in one read-only report.
#
#   --updates   also ask Apple Software Update for pending updates (slower)
#
# Nothing is changed, quit or restarted, and nothing needs administrator rights.
set -eu
. "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/lib.sh"
require_macos

UPDATES=0
while [ "$#" -gt 0 ]; do
    case "$1" in
        --updates) UPDATES=1; shift ;;
        --help|-h) sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
done

WARN=0
ok() { printf '  [ok]   %s\n' "$1"; }
warn() { printf '  [warn] %s\n' "$1"; WARN=$((WARN + 1)); }
note() { printf '  [note] %s\n' "$1"; }

printf 'Optimus Mac health check (read-only)\n'
printf '%s, macOS %s, %s\n' "$(sysctl -n hw.model 2>/dev/null || printf Mac)" "$(macos_version)" "$(uname -m)"

printf '\nUptime and load\n'
BOOT=$(sysctl -n kern.boottime 2>/dev/null | sed -n 's/.*sec = \([0-9]*\).*/\1/p')
if [ -n "$BOOT" ]; then
    DAYS=$(( ( $(date +%s) - BOOT ) / 86400 ))
    if [ "$DAYS" -ge 14 ]; then warn "Up for $DAYS days; a restart clears memory leaks and finishes pending updates"
    else ok "Up for $DAYS day(s)"; fi
fi
note "Load averages: $(sysctl -n vm.loadavg 2>/dev/null | tr -d '{}' | sed 's/^ *//') on $(sysctl -n hw.ncpu 2>/dev/null) CPU(s)"

printf '\nMemory\n'
MEM_BYTES=$(sysctl -n hw.memsize 2>/dev/null || printf 0)
note "Installed memory: $(human "$((MEM_BYTES / 1024))")"
FREE_PCT=$(memory_pressure -Q 2>/dev/null | sed -n 's/.*free percentage: *\([0-9]*\)%.*/\1/p')
if [ -n "$FREE_PCT" ]; then
    if [ "$FREE_PCT" -lt 15 ]; then warn "Memory pressure is high (${FREE_PCT}% free); quit unused apps or browser tabs"
    else ok "Memory pressure is normal (${FREE_PCT}% free)"; fi
fi
SWAP=$(sysctl -n vm.swapusage 2>/dev/null || true)
SWAP_USED=$(printf '%s' "$SWAP" | sed -n 's/.*used = \([0-9.]*\)M.*/\1/p' | cut -d. -f1)
if [ -n "$SWAP_USED" ]; then
    if [ "$SWAP_USED" -ge 4096 ]; then warn "Swap in use: ${SWAP_USED} MB; this Mac is short of memory for its workload"
    else ok "Swap in use: ${SWAP_USED} MB"; fi
fi
printf '  Top memory users\n'
ps -Aceo rss=,comm= -m 2>/dev/null | head -n 5 | while read -r rss comm; do
    printf '    %10s  %s\n' "$(human "$rss")" "$comm"
done

printf '\nCPU\n'
printf '  Top CPU users right now\n'
ps -Aceo pcpu=,comm= -r 2>/dev/null | head -n 5 | while read -r pcpu comm; do
    printf '    %9s%%  %s\n' "$pcpu" "$comm"
done
HOGS=$(ps -Aceo pcpu=,comm= -r 2>/dev/null | awk '$1 >= 90 {c++} END {print c + 0}')
[ "$HOGS" -eq 0 ] || warn "$HOGS process(es) are using a full CPU core; check Activity Monitor"
THERM=$(pmset -g therm 2>/dev/null || true)
case "$THERM" in
    *"CPU_Speed_Limit"*)
        LIMIT=$(printf '%s\n' "$THERM" | sed -n 's/.*CPU_Speed_Limit *= *\([0-9]*\).*/\1/p')
        if [ -n "$LIMIT" ] && [ "$LIMIT" -lt 100 ]; then warn "The CPU is slowed to ${LIMIT}% because of heat"; else ok 'No heat throttling'; fi ;;
    *"No thermal warning level has been recorded"*|*"Thermal warning level: Nominal"*|'') ok 'No heat throttling reported' ;;
    *) note "$(printf '%s\n' "$THERM" | grep -i 'level' | head -n 1)" ;;
esac

POWER=$(system_profiler SPPowerDataType 2>/dev/null || true)
if printf '%s\n' "$POWER" | grep -q 'Cycle Count'; then
    printf '\nBattery\n'
    CYCLES=$(printf '%s\n' "$POWER" | sed -n 's/^ *Cycle Count: *//p' | head -n 1)
    COND=$(printf '%s\n' "$POWER" | sed -n 's/^ *Condition: *//p' | head -n 1)
    MAXCAP=$(printf '%s\n' "$POWER" | sed -n 's/^ *Maximum Capacity: *//p' | head -n 1)
    case "$COND" in
        Normal|'') ok "Condition ${COND:-not reported}, ${CYCLES:-?} cycles${MAXCAP:+, maximum capacity $MAXCAP}" ;;
        *) warn "Battery condition: $COND (${CYCLES:-?} cycles${MAXCAP:+, $MAXCAP}); consider a battery service" ;;
    esac
    note "$(pmset -g batt 2>/dev/null | sed -n '2p' | sed 's/^[^)]*) *//; s/	/ /g')"
fi

printf '\nBackups and indexing\n'
TM_DEST=$(tmutil destinationinfo 2>/dev/null || true)
case "$TM_DEST" in
    *"Name"*)
        LATEST=$(tmutil latestbackup 2>/dev/null || true)
        if [ -n "$LATEST" ]; then
            ok "Time Machine is set up; latest backup: $(basename "$LATEST")"
        else
            note 'Time Machine is set up (backup dates need Full Disk Access to read)'
        fi ;;
    *) warn 'Time Machine has no backup disk; set one up in Time Machine settings' ;;
esac
case "$(mdutil -s / 2>/dev/null || true)" in
    *"Indexing enabled"*) ok 'Spotlight indexing is on for the startup disk' ;;
    *"Indexing disabled"*) note 'Spotlight indexing is off for the startup disk' ;;
esac
if pgrep -xq mds_stores 2>/dev/null && [ "$(ps -Aceo pcpu=,comm= | awk '$2 == "mds_stores" {print int($1)}' | head -n 1)" -ge 50 ] 2>/dev/null; then
    note 'Spotlight is busy indexing; it slows down for a while after updates or new files'
fi

printf '\nStorage\n'
AVAIL_KIB=$(df -k / 2>/dev/null | awk 'NR == 2 {print $4}')
SIZE_KIB=$(df -k / 2>/dev/null | awk 'NR == 2 {print $2}')
if [ -n "$AVAIL_KIB" ] && [ -n "$SIZE_KIB" ] && [ "$SIZE_KIB" -gt 0 ]; then
    PCT=$((AVAIL_KIB * 100 / SIZE_KIB))
    if [ "$PCT" -lt 10 ]; then warn "Only $(human "$AVAIL_KIB") (${PCT}%) free on the startup disk; macOS slows down below about 10%"
    else ok "$(human "$AVAIL_KIB") (${PCT}%) free on the startup disk"; fi
fi

if [ "$UPDATES" -eq 1 ]; then
    printf '\nApple software updates\n'
    LIST=$(softwareupdate -l 2>&1 || true)
    case "$LIST" in
        *"No new software available"*) ok 'macOS and Apple apps are up to date' ;;
        *"Label:"*) warn "Updates are waiting: $(printf '%s\n' "$LIST" | sed -n 's/^\* Label: //p' | paste -sd ';' - | sed 's/;/; /g')" ;;
        *) note 'Software Update could not be reached' ;;
    esac
fi

printf '\n%s warning(s). Nothing was changed.\n' "$WARN"
[ "$WARN" -eq 0 ]
