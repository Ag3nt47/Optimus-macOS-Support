#!/bin/sh
# macOS counterpart of Optimus's Windows Defender quick-scan review.
#
# macOS has no on-demand antivirus command. Its built-in protection is
# XProtect (signature scanning, updated in the background), XProtect
# Remediator (periodic scans, macOS 12.3+), Gatekeeper and System Integrity
# Protection. This script reports their state and update freshness. Read-only:
# nothing is scanned, removed, enabled or elevated.
set -eu
. "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/lib.sh"
require_macos

WARN=0
ok() { printf '  [ok]   %s\n' "$1"; }
warn() { printf '  [warn] %s\n' "$1"; WARN=$((WARN + 1)); }
note() { printf '  [note] %s\n' "$1"; }

printf 'macOS built-in protection review (read-only)\n\n'
for plist in \
    /Library/Apple/System/Library/CoreServices/XProtect.bundle/Contents/Info.plist \
    /System/Library/CoreServices/XProtect.bundle/Contents/Info.plist; do
    if [ -f "$plist" ]; then
        version=$(defaults read "${plist%.plist}" CFBundleShortVersionString 2>/dev/null || printf unknown)
        age_days=$(( ( $(date +%s) - $(stat -f %m "$plist") ) / 86400 ))
        if [ "$age_days" -le 30 ]; then
            ok "XProtect definitions $version (updated $age_days day(s) ago)"
        else
            warn "XProtect definitions $version were last updated $age_days days ago; check Software Update settings"
        fi
        break
    fi
done
if [ -x /Library/Apple/System/Library/CoreServices/XProtect.app/Contents/MacOS/XProtectRemediatorMRTv3 ] || \
        [ -d /Library/Apple/System/Library/CoreServices/XProtect.app ]; then
    ok 'XProtect Remediator is present (periodic background malware scans)'
elif [ -d /Library/Apple/System/Library/CoreServices/MRT.app ] || [ -d /System/Library/CoreServices/MRT.app ]; then
    note 'Malware Removal Tool (pre-12.3 remediation) is present'
else
    note 'No Apple remediation tool was found on this macOS version'
fi
case "$(spctl --status 2>/dev/null || true)" in
    *enabled*) ok 'Gatekeeper assessments are enabled' ;;
    *disabled*) warn 'Gatekeeper assessments are disabled' ;;
    *) note 'Gatekeeper state could not be read' ;;
esac
SIP=$(csrutil status 2>/dev/null || true)
case "$SIP" in
    *"Custom Configuration"*) warn 'System Integrity Protection is partly disabled (custom configuration)' ;;
    *"status: enabled"*) ok 'System Integrity Protection is enabled' ;;
    *"status: disabled"*) warn 'System Integrity Protection is disabled' ;;
    *) note 'System Integrity Protection state could not be read' ;;
esac
case "$(fdesetup status 2>/dev/null || true)" in
    *"FileVault is On"*) ok 'FileVault disk encryption is on' ;;
    *"FileVault is Off"*) warn 'FileVault disk encryption is off' ;;
    *) note 'FileVault state could not be read' ;;
esac
case "$(/usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate 2>/dev/null || true)" in
    *"State = 0"*|*disabled*) warn 'The application firewall is off' ;;
    *enabled*) ok 'The application firewall is on' ;;
    *) note 'Firewall state could not be read' ;;
esac
AUTO=$(defaults read /Library/Preferences/com.apple.SoftwareUpdate ConfigDataInstall 2>/dev/null || printf unknown)
case "$AUTO" in
    1) ok 'Security responses and system files install automatically' ;;
    0) warn 'Automatic installation of security responses is turned off' ;;
    *) note 'Automatic security-response setting could not be read (default is on)' ;;
esac
printf '\n%s warning(s). Optimus did not scan, remove or change anything.\n' "$WARN"
[ "$WARN" -eq 0 ]
