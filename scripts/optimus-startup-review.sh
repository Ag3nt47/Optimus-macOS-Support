#!/bin/sh
# macOS counterpart of Optimus's Windows startup-entry and service inventory.
#
# Windows startup lives in Run keys, scheduled tasks and services; macOS uses
# launchd agents and daemons. This lists them with the program each starts and
# whether that program still exists. Read-only: nothing is unloaded, disabled
# or deleted. Login items managed in System Settings need administrator rights
# to enumerate and are not listed.
set -eu
. "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/lib.sh"
require_macos

print_scope() {
    label=$1; dir=$2
    [ -d "$dir" ] || return 0
    printf '\n%s (%s)\n' "$label" "$dir"
    found=0
    for plist in "$dir"/*.plist; do
        [ -e "$plist" ] || continue
        found=1
        name=$(basename "$plist" .plist)
        program=
        if [ -r "$plist" ]; then
            program=$(/usr/libexec/PlistBuddy -c 'Print :Program' "$plist" 2>/dev/null || \
                      /usr/libexec/PlistBuddy -c 'Print :ProgramArguments:0' "$plist" 2>/dev/null || true)
        fi
        if [ ! -r "$plist" ]; then
            state='not readable by this account'
        elif [ -z "$program" ]; then
            state='no program declared'
        elif [ -e "$program" ]; then
            state=$program
        else
            state="MISSING: $program"
        fi
        loaded=''
        if [ "$label" = 'Your launch agents' ] && launchctl list 2>/dev/null | awk '{print $3}' | grep -qxF -- "$name"; then
            loaded=' [loaded]'
        fi
        printf '  %-52s %s%s\n' "$name" "$state" "$loaded"
    done
    [ "$found" -eq 1 ] || printf '  (none)\n'
}

printf 'macOS startup review (read-only)\n'
print_scope 'Your launch agents' "$HOME/Library/LaunchAgents"
print_scope 'All-user launch agents' /Library/LaunchAgents
print_scope 'System launch daemons (third-party)' /Library/LaunchDaemons
if [ -d /Library/StartupItems ] && [ -n "$(ls -A /Library/StartupItems 2>/dev/null)" ]; then
    printf '\nLegacy startup items (/Library/StartupItems)\n'
    ls -1 /Library/StartupItems | sed 's/^/  /'
fi
printf '\n%s\n' 'Entries marked MISSING point at a program that no longer exists; the app was probably removed without its helper.'
printf '%s\n' 'To change startup items use System Settings > General > Login Items, or the app that installed them.'
