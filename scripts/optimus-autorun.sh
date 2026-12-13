#!/bin/sh
# Runs the macOS support package's checks in one pass. Optimus starts this
# automatically after it launches; you can also run it yourself.
#
#   (no option)                 run every read-only check, save the reports
#   --clean                     afterwards run the deep clean (optimus-mac-cleanup.sh --clean)
#   --full                      also run the slower duplicate finder
#   --quiet                     print only the summary file path
#   --no-notify                 no Notification Center banner
#   --install-schedule [daily|weekly]   also run on a schedule (per-user LaunchAgent)
#   --remove-schedule           stop the scheduled runs
#   --status                    show the latest run and the schedule
#
# Reports go to ~/Library/Application Support/Optimus/macos-support/reports/
# (the latest ten runs are kept). summary.json is what Optimus reads. Checks
# are read-only unless --clean is given; nothing needs administrator rights.
set -eu
HERE="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
. "$HERE/lib.sh"
require_macos

LABEL=io.github.ag3nt47.optimus.macos-support
AGENT="$HOME/Library/LaunchAgents/$LABEL.plist"
REPORTS="$SUPPORT_HOME/reports"
CHECK_SECONDS=${OPTIMUS_CHECK_SECONDS:-180}
case "$CHECK_SECONDS" in ''|*[!0-9]*) CHECK_SECONDS=180 ;; esac
VERSION=$(sed -n 's/^# optimus-macos-support //p' "$HERE/../pack-manifest.txt" 2>/dev/null || true)
[ -n "$VERSION" ] || VERSION=$(sed -n 's/^version=//p' "$SUPPORT_HOME/installed.txt" 2>/dev/null || true)
[ -n "$VERSION" ] || VERSION=unknown

CLEAN=0; FULL=0; QUIET=0; NOTIFY=1; MODE=run; SCHEDULE=weekly
while [ "$#" -gt 0 ]; do
    case "$1" in
        --clean) CLEAN=1; shift ;;
        --full) FULL=1; shift ;;
        --quiet) QUIET=1; shift ;;
        --no-notify) NOTIFY=0; shift ;;
        --install-schedule)
            MODE=install; shift
            case "${1:-}" in daily|weekly) SCHEDULE=$1; shift ;; esac ;;
        --remove-schedule) MODE=remove; shift ;;
        --status) MODE=status; shift ;;
        --help|-h) sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
done

agent_loaded() { launchctl list 2>/dev/null | awk '{print $3}' | grep -qxF "$LABEL"; }

if [ "$MODE" = remove ]; then
    if [ -f "$AGENT" ]; then
        launchctl bootout "gui/$(id -u)" "$AGENT" >/dev/null 2>&1 || launchctl unload "$AGENT" >/dev/null 2>&1 || true
        rm -f -- "$AGENT"
        printf 'Scheduled Mac checks were turned off.\n'
    else
        printf 'No scheduled Mac checks were set up.\n'
    fi
    exit 0
fi

if [ "$MODE" = install ]; then
    # The agent runs the copy behind the "current" link, so package updates
    # are picked up without rewriting it.
    TARGET="$SUPPORT_HOME/current/scripts/optimus-autorun.sh"
    [ -f "$TARGET" ] || TARGET="$HERE/optimus-autorun.sh"
    case "$TARGET" in *'<'*|*'>'*|*'&'*) printf '%s\n' 'Unsupported characters in the script path.' >&2; exit 2 ;; esac
    if [ "$SCHEDULE" = daily ]; then
        WHEN='<dict><key>Hour</key><integer>11</integer><key>Minute</key><integer>17</integer></dict>'
    else
        WHEN='<dict><key>Weekday</key><integer>1</integer><key>Hour</key><integer>11</integer><key>Minute</key><integer>17</integer></dict>'
    fi
    mkdir -p "$HOME/Library/LaunchAgents"
    cat > "$AGENT.tmp" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key><string>$LABEL</string>
    <key>ProgramArguments</key>
    <array><string>/bin/sh</string><string>$TARGET</string><string>--quiet</string></array>
    <key>StartCalendarInterval</key>$WHEN
    <key>ProcessType</key><string>Background</string>
    <key>LowPriorityIO</key><true/>
    <key>Nice</key><integer>10</integer>
    <key>StandardOutPath</key><string>/dev/null</string>
    <key>StandardErrorPath</key><string>/dev/null</string>
</dict>
</plist>
PLIST
    plutil -lint "$AGENT.tmp" >/dev/null || { rm -f -- "$AGENT.tmp"; printf '%s\n' 'Could not write a valid schedule.' >&2; exit 1; }
    launchctl bootout "gui/$(id -u)" "$AGENT" >/dev/null 2>&1 || launchctl unload "$AGENT" >/dev/null 2>&1 || true
    mv -f -- "$AGENT.tmp" "$AGENT"
    launchctl bootstrap "gui/$(id -u)" "$AGENT" >/dev/null 2>&1 || launchctl load -w "$AGENT" >/dev/null 2>&1 || true
    printf 'Mac checks will run %s (%s).\n' "$SCHEDULE" "$AGENT"
    exit 0
fi

if [ "$MODE" = status ]; then
    printf 'macOS support package %s\n' "$VERSION"
    if [ -f "$REPORTS/latest/summary.json" ]; then
        printf 'Latest run: %s\n' "$(cd -P "$REPORTS/latest" && pwd)"
        cat "$REPORTS/latest/summary.json"
    else
        printf 'No runs yet.\n'
    fi
    if [ -f "$AGENT" ]; then
        printf 'Schedule: on%s\n' "$(agent_loaded && printf ' (loaded)' || printf ' (loads at next sign-in)')"
    else
        printf 'Schedule: off (run with --install-schedule to turn it on)\n'
    fi
    exit 0
fi

# ── Run ────────────────────────────────────────────────────────────────────
mkdir -p "$REPORTS"
chmod 700 "$SUPPORT_HOME" "$REPORTS" 2>/dev/null || true
LOCK="$REPORTS/.lock"
if ! mkdir "$LOCK" 2>/dev/null; then
    # A lock older than an hour belongs to a run that was interrupted.
    if [ -n "$(find "$LOCK" -maxdepth 0 -mmin +60 2>/dev/null)" ]; then
        rm -rf -- "$LOCK"; mkdir "$LOCK"
    else
        printf '%s\n' 'Another Mac check run is in progress.' >&2
        exit 3
    fi
fi
RUN="$REPORTS/$(date +%Y%m%d-%H%M%S)-$$"
mkdir -m 700 "$RUN"
trap 'rm -rf -- "$LOCK"' EXIT
trap 'exit 130' INT
trap 'exit 143' HUP TERM

STARTED=$(date +%s)
CHECKS="compat|optimus-compat.sh|
security|optimus-security-review.sh|
malware|optimus-malware-scan.sh|--no-clamav
health|optimus-system-health.sh|
storage|optimus-storage-health.sh|
space|check-optimus-drive-space.sh|
startup|optimus-startup-review.sh|
cleanup|optimus-mac-cleanup.sh|--json
leftovers|optimus-app-leftovers.sh|
large-files|optimus-large-files.sh|--top 15"
[ "$FULL" -eq 0 ] || CHECKS="$CHECKS
duplicates|optimus-duplicates.sh|"
[ "$CLEAN" -eq 0 ] || CHECKS="$CHECKS
deep-clean|optimus-mac-cleanup.sh|--clean"

run_check() {  # run_check NAME SCRIPT ARGS -> exit status (124 on timeout)
    out="$RUN/$1.txt"
    # shellcheck disable=SC2086
    /bin/sh "$HERE/$2" $3 > "$out" 2>&1 &
    pid=$!
    # The watchdog must not hold the caller's output open after the check ends.
    ( sleep "$CHECK_SECONDS"; kill "$pid" 2>/dev/null && printf '\n[timed out after %ss]\n' "$CHECK_SECONDS" >> "$out" ) </dev/null >/dev/null 2>&1 &
    watchdog=$!
    status=0
    wait "$pid" || status=$?
    kill "$watchdog" 2>/dev/null || true
    wait "$watchdog" 2>/dev/null || true
    grep -q '^\[timed out' "$out" 2>/dev/null && status=124
    return "$status"
}

WARNINGS=0; FAILED=0; ENTRIES=
while IFS='|' read -r name script args; do
    [ -n "$name" ] || continue
    [ -f "$HERE/$script" ] || continue
    status=0
    run_check "$name" "$script" "$args" || status=$?
    warns=$(grep -c '\[warn\]' "$RUN/$name.txt" 2>/dev/null || true)
    case "$status" in
        0) state=ok ;;
        1) state=attention; [ "${warns:-0}" -gt 0 ] || warns=1 ;;
        124) state=timeout; FAILED=$((FAILED + 1)) ;;
        *) state=error; FAILED=$((FAILED + 1)) ;;
    esac
    WARNINGS=$((WARNINGS + ${warns:-0}))
    ENTRIES="$ENTRIES${ENTRIES:+,}{\"name\":\"$name\",\"state\":\"$state\",\"exit\":$status,\"warnings\":${warns:-0},\"report\":\"$name.txt\"}"
    [ "$QUIET" -eq 1 ] || printf '  %-12s %s\n' "$name" "$state"
done <<EOF
$CHECKS
EOF

RECLAIM=$(sed -n 's/.*"reclaimable_kib":\([0-9]*\).*/\1/p' "$RUN/cleanup.txt" 2>/dev/null | head -n 1)
RECLAIM=${RECLAIM:-0}
FREED_TEXT=
if [ -f "$RUN/deep-clean.txt" ]; then
    FREED_TEXT=$(sed -n 's/^Freed about \(.*\)\. .*/\1/p' "$RUN/deep-clean.txt" | head -n 1)
fi
FINISHED=$(date +%s)
MESSAGE="$WARNINGS warning(s); $(human "$RECLAIM") can be cleaned."
[ -z "$FREED_TEXT" ] || MESSAGE="$WARNINGS warning(s); freed about $FREED_TEXT."
[ "$FAILED" -eq 0 ] || MESSAGE="$MESSAGE $FAILED check(s) did not finish."

cat > "$RUN/summary.json.tmp" <<JSON
{"schema":1,"package_version":"$(json_escape "$VERSION")","macos":"$(macos_version)","arch":"$(uname -m)","started_at":$STARTED,"finished_at":$FINISHED,"warnings":$WARNINGS,"failed_checks":$FAILED,"reclaimable_kib":$RECLAIM,"cleaned":$([ "$CLEAN" -eq 1 ] && printf true || printf false),"message":"$(json_escape "$MESSAGE")","report_dir":"$(json_escape "$RUN")","checks":[$ENTRIES]}
JSON
mv -f -- "$RUN/summary.json.tmp" "$RUN/summary.json"
ln -s "$(basename "$RUN")" "$REPORTS/.latest-new" 2>/dev/null && mv -f -h "$REPORTS/.latest-new" "$REPORTS/latest" 2>/dev/null || {
    rm -f "$REPORTS/latest" "$REPORTS/.latest-new"; ln -s "$(basename "$RUN")" "$REPORTS/latest"; }

# Keep the newest ten runs.
ls -1d "$REPORTS"/[0-9]*-* 2>/dev/null | sort -r | tail -n +11 | while IFS= read -r old; do
    inside_home "$old" && rm -rf -- "$old"
done

[ "$NOTIFY" -eq 0 ] || notify 'Optimus Mac checks finished' "$MESSAGE"
if [ "$QUIET" -eq 1 ]; then
    printf '%s\n' "$RUN/summary.json"
else
    printf '\n%s\nReports: %s\n' "$MESSAGE" "$RUN"
fi
exit 0
