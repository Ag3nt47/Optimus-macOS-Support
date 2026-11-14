#!/bin/sh
# Reports which Optimus download fits this Mac, how well this macOS version is
# covered, and which macOS tools Optimus and these scripts can use. Read-only.
set -eu
. "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/lib.sh"
require_macos

VERSION=$(macos_version); MAJOR=$(macos_major); MINOR=$(macos_minor)
ARCH=$(uname -m)
if [ "$ARCH" = x86_64 ] && [ "$(sysctl -in sysctl.proc_translated 2>/dev/null || true)" = 1 ]; then
    ARCH=arm64
fi
case "$ARCH" in
    arm64) DOWNLOAD='Optimus-macOS-arm64.zip (Apple Silicon)'; TESTED=26 ;;
    *) DOWNLOAD='Optimus-macOS-x64.zip (Intel)'; TESTED=15 ;;
esac
have() { if [ -x "$1" ]; then printf 'yes'; else printf 'no'; fi; }
at_least() { [ "$MAJOR" -gt "$1" ] || { [ "$MAJOR" -eq "$1" ] && [ "${MINOR:-0}" -ge "$2" ]; }; }

printf 'macOS version : %s (%s)\n' "$VERSION" "$ARCH"
printf 'Download      : %s\n' "$DOWNLOAD"
if [ "$MAJOR" -ge "$TESTED" ]; then
    printf 'Coverage      : this macOS is at or above the release-tested version (macOS %s)\n' "$TESTED"
elif [ "$MAJOR" -ge 13 ]; then
    printf 'Coverage      : older than the release-tested macOS %s; usable, not runtime-validated\n' "$TESTED"
elif at_least 11 0; then
    printf 'Coverage      : the bundled Qt needs a newer macOS; use the editable source with a compatible Python/Qt\n'
else
    printf 'Coverage      : too old for the app; the read-only scripts below still work\n'
fi
printf '\nTools available on this Mac\n'
printf '  %-38s %s\n' 'Apple Software Update (softwareupdate)' "$(have /usr/sbin/softwareupdate)"
BREW=no; for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do [ -x "$b" ] && BREW="yes ($b)"; done
printf '  %-38s %s\n' 'Homebrew' "$BREW"
MAS=no; [ -x "$HOME/Library/Application Support/Optimus/providers/mas/7.0.0/$ARCH/mas" ] && MAS=yes
printf '  %-38s %s\n' 'Optimus Mac App Store provider' "$MAS"
printf '  %-38s %s\n' 'Time Machine local snapshots (tmutil)' "$(if at_least 10 13; then have /usr/bin/tmutil; else printf 'needs 10.13 (APFS)'; fi)"
printf '  %-38s %s\n' 'Unified log (log)' "$(have /usr/bin/log)"
printf '  %-38s %s\n' 'Disk SMART status (diskutil)' "$(have /usr/sbin/diskutil)"
printf '  %-38s %s\n' 'Code signatures (codesign)' "$(have /usr/bin/codesign)"
if at_least 13 0; then SETTINGS='System Settings'; else SETTINGS='System Preferences'; fi
printf '\nOn this macOS, privacy and login-item controls are in %s.\n' "$SETTINGS"
