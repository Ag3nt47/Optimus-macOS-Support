#!/bin/sh
# macOS counterpart of the Windows network troubleshooting steps
# ("ipconfig /flushdns", "netsh winsock reset").
#
# Default: show the commands for this macOS version and current DNS state.
# Read-only. Flushing the DNS cache on macOS needs administrator rights, so
# this script never runs it; it prints the exact command for you to run.
set -eu
. "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/lib.sh"
require_macos

MAJOR=$(macos_major); MINOR=$(macos_minor)
if [ "$MAJOR" -ge 11 ] || { [ "$MAJOR" -eq 10 ] && [ "$MINOR" -ge 11 ]; }; then
    FLUSH='sudo dscacheutil -flushcache; sudo killall -HUP mDNSResponder'
else
    FLUSH='sudo discoveryutil mdnsflushcache  # macOS 10.10'
fi
printf 'DNS servers in use\n'
scutil --dns 2>/dev/null | awk '/nameserver\[[0-9]+\]/ {print "  " $3}' | sort -u
printf '\nNetwork services (order of preference)\n'
networksetup -listnetworkserviceorder 2>/dev/null | sed -n 's/^([0-9]*) /  /p'
printf '\nWindows "ipconfig /flushdns" equivalent on macOS %s:\n  %s\n' "$(macos_version)" "$FLUSH"
printf '%s\n' 'Windows "netsh winsock reset" has no macOS equivalent; turning Wi-Fi off and on, or removing and re-adding the network service in Network settings, resets the stack.'
