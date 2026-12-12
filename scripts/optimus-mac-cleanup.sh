#!/bin/sh
# Optimus Mac deep clean: the macOS counterpart of a CCleaner-style sweep.
#
# Default is a SCAN: it measures every location and changes nothing.
#   --clean          remove what the scan lists as safe to remove
#   --empty-trash    also empty your Bin (~/.Trash); never implied by --clean
#   --privacy        also clear recent-documents lists and Quick Look thumbnails
#   --json           print the scan as JSON (for Optimus)
#
# Every location is inside your home folder and holds rebuildable data
# (caches, logs, build products, old downloads of installers you already
# have). Documents, photos, mail, passwords, bookmarks, cookies, history and
# app settings are never touched. A location whose app is running is skipped.
# Files changed in the last few days are kept. Nothing asks for administrator
# rights and nothing outside your home folder is removed.
set -eu
. "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/lib.sh"
require_macos

CLEAN=0; EMPTY_TRASH=0; PRIVACY=0; JSON=0
while [ "$#" -gt 0 ]; do
    case "$1" in
        --clean) CLEAN=1; shift ;;
        --empty-trash) EMPTY_TRASH=1; shift ;;
        --privacy) PRIVACY=1; shift ;;
        --json) JSON=1; shift ;;
        --help|-h) sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
done
[ "$JSON" -eq 0 ] || [ "$CLEAN" -eq 0 ] || { printf '%s\n' '--json is for scans only.' >&2; exit 2; }

L="$HOME/Library"
C="$L/Caches"
AS="$L/Application Support"
DEV="$L/Developer"

# Target table: id | label | path | min age in days | processes that block it
# Age 0 = every file; otherwise only files not modified for that many days.
# Several blocking processes are separated by commas.
TARGETS=$(cat <<EOF
user-caches|App caches (older than 3 days)|$C|3|
user-logs|App logs (older than 7 days)|$L/Logs|7|
safari-cache|Safari cache|$C/com.apple.Safari|0|Safari
chrome-cache|Google Chrome cache|$C/Google/Chrome|0|Google Chrome
edge-cache|Microsoft Edge cache|$C/Microsoft Edge|0|Microsoft Edge
brave-cache|Brave cache|$C/BraveSoftware|0|Brave Browser
firefox-cache|Firefox cache|$C/Firefox|0|firefox
arc-cache|Arc cache|$C/Arc|0|Arc
opera-cache|Opera cache|$C/com.operasoftware.Opera|0|Opera
vivaldi-cache|Vivaldi cache|$C/Vivaldi|0|Vivaldi
slack-cache|Slack cache|$AS/Slack/Cache|0|Slack
slack-sw-cache|Slack service-worker cache|$AS/Slack/Service Worker/CacheStorage|0|Slack
discord-cache|Discord cache|$AS/discord/Cache|0|Discord
discord-code-cache|Discord code cache|$AS/discord/Code Cache|0|Discord
vscode-cache|VS Code cache|$AS/Code/Cache|0|Electron,Code
vscode-cached-data|VS Code compiled-code cache|$AS/Code/CachedData|7|Electron,Code
vscode-vsix|VS Code extension downloads|$AS/Code/CachedExtensionVSIXs|0|Electron,Code
spotify-cache|Spotify cache|$C/com.spotify.client|0|Spotify
xcode-derived|Xcode DerivedData|$DEV/Xcode/DerivedData|0|Xcode
xcode-device-logs|Xcode device logs|$DEV/Xcode/iOS Device Logs|0|Xcode
xcode-previews|SwiftUI preview data|$DEV/Xcode/UserData/Previews|0|Xcode
xcode-products|Xcode Products|$DEV/Xcode/Products|0|Xcode
xcode-device-support|iOS/watchOS device support files (older than 90 days)|$DEV/Xcode/iOS DeviceSupport|90|Xcode
xcode-watch-support|watchOS device support files (older than 90 days)|$DEV/Xcode/watchOS DeviceSupport|90|Xcode
simulator-caches|Simulator caches|$DEV/CoreSimulator/Caches|0|Simulator
npm-cache|npm cache|$HOME/.npm/_cacache|0|
yarn-cache|Yarn cache|$C/Yarn|0|
pnpm-cache|pnpm metadata cache|$C/pnpm|0|
cocoapods-cache|CocoaPods cache|$C/CocoaPods|0|pod
gradle-cache|Gradle caches (older than 30 days)|$HOME/.gradle/caches|30|java
cargo-cache|Cargo download cache|$HOME/.cargo/registry/cache|0|cargo
go-build-cache|Go build cache|$C/go-build|0|go
pip-cache|pip cache|$C/pip|0|pip
composer-cache|Composer cache|$C/composer|0|composer
ios-updates|Downloaded iPhone/iPad updates (.ipsw)|$L/iTunes|0|Music
EOF
)

# Skip the generic sweep inside folders that have their own row, Apple
# folders macOS manages itself, and Optimus's own data.
CACHE_EXCLUDES='com.apple.* Google Microsoft?Edge BraveSoftware Firefox Arc com.operasoftware.Opera Vivaldi Yarn pnpm CocoaPods go-build pip composer com.spotify.client Homebrew Optimus CloudKit'

# Positional arguments for find that leave out CACHE_EXCLUDES (no globbing).
cache_exclusions() {
    set -f
    for pattern in $CACHE_EXCLUDES; do
        printf '%s\n' "$C/$pattern"
    done
    set +f
}

measure() {  # measure PATH AGE -> KiB eligible for removal
    path=$1; age=$2
    [ -d "$path" ] && inside_home "$path" || { printf '0'; return; }
    if [ "$age" -eq 0 ]; then
        find -x "$path" -type f -print0 2>/dev/null
    elif [ "$path" = "$C" ]; then
        set --
        while IFS= read -r excluded; do set -- "$@" ! -path "$excluded" ! -path "$excluded/*"; done <<LIST
$(cache_exclusions)
LIST
        find -x "$path" -type f -mtime +"$age" "$@" -print0 2>/dev/null
    else
        find -x "$path" -type f -mtime +"$age" -print0 2>/dev/null
    fi | xargs -0 stat -f %b 2>/dev/null | awk '{s += $1} END {printf "%d", s / 2}'
}

purge() {  # purge PATH AGE -> removes eligible files; prints nothing
    path=$1; age=$2
    [ -d "$path" ] && inside_home "$path" || return 0
    case "$path" in "$HOME"|"$L"|"$AS"|"$DEV") return 0 ;; esac
    if [ "$path" = "$L/iTunes" ]; then
        find -x "$path" -type f -name '*.ipsw' -delete 2>/dev/null || true
        return 0
    fi
    if [ "$path" = "$C" ]; then
        set --
        while IFS= read -r excluded; do set -- "$@" ! -path "$excluded" ! -path "$excluded/*"; done <<LIST
$(cache_exclusions)
LIST
        find -x "$path" -type f -mtime +"$age" "$@" -delete 2>/dev/null || true
        find -x "$path" -mindepth 2 -type d -empty "$@" -delete 2>/dev/null || true
        return 0
    fi
    if [ "$age" -eq 0 ]; then
        find -x "$path" -mindepth 1 -delete 2>/dev/null || true
    else
        find -x "$path" -type f -mtime +"$age" -delete 2>/dev/null || true
        find -x "$path" -mindepth 1 -type d -empty -delete 2>/dev/null || true
    fi
}

TOTAL=0; FREED=0; SKIPPED=0
TAB="$(printf '\t')"
RESULTS=$(printf '%s\n' "$TARGETS" | while IFS='|' read -r id label path age procs; do
    [ -n "$id" ] || continue
    [ -e "$path" ] || continue
    if [ "$id" = ios-updates ]; then
        kib=$(find -x "$path" -type f -name '*.ipsw' -print0 2>/dev/null | xargs -0 stat -f %b 2>/dev/null | awk '{s += $1} END {printf "%d", s / 2}')
    else
        kib=$(measure "$path" "$age")
    fi
    [ "${kib:-0}" -gt 0 ] || continue
    state=ready
    if [ -n "$procs" ]; then
        old_ifs=$IFS; IFS=,
        # shellcheck disable=SC2086
        set -- $procs
        IFS=$old_ifs
        if app_running "$@"; then state=in-use; fi
    fi
    printf '%s%s%s%s%s%s%s%s%s\n' "$id" "$TAB" "$label" "$TAB" "$path" "$TAB" "$kib" "$TAB" "$state"
done)

# Tools that clean their own caches (only reported in a scan).
BREW=
for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do [ -x "$b" ] && BREW=$b && break; done
XCRUN=
if [ -x /usr/bin/xcrun ] && /usr/bin/xcode-select -p >/dev/null 2>&1 && [ -d "$DEV/CoreSimulator/Devices" ]; then XCRUN=/usr/bin/xcrun; fi
TRASH_KIB=0
[ -d "$HOME/.Trash" ] && TRASH_KIB=$(kib_of "$HOME/.Trash")

if [ "$JSON" -eq 1 ]; then
    printf '{"schema":1,"mode":"scan","targets":['
    first=1
    printf '%s\n' "$RESULTS" | while IFS="$TAB" read -r id label path kib state; do
        [ -n "$id" ] || continue
        [ "$first" -eq 1 ] || printf ','
        first=0
        printf '{"id":"%s","label":"%s","path":"%s","kib":%s,"state":"%s"}' \
            "$id" "$(json_escape "$label")" "$(json_escape "$path")" "$kib" "$state"
    done
    total=$(printf '%s\n' "$RESULTS" | awk -F"$TAB" '$5 == "ready" {s += $4} END {printf "%d", s}')
    printf '],"reclaimable_kib":%s,"trash_kib":%s,"homebrew":%s,"simulators":%s}\n' \
        "$total" "${TRASH_KIB:-0}" "$([ -n "$BREW" ] && printf true || printf false)" \
        "$([ -n "$XCRUN" ] && printf true || printf false)"
    exit 0
fi

if [ "$CLEAN" -eq 1 ]; then printf 'Optimus Mac deep clean\n\n'; else printf 'Optimus Mac deep clean (scan only; nothing changed)\n\n'; fi
printf '%-52s %10s  %s\n' 'Location' 'Size' 'State'
while IFS="$TAB" read -r id label path kib state; do
    [ -n "$id" ] || continue
    TOTAL=$((TOTAL + kib))
    if [ "$state" = in-use ]; then
        SKIPPED=$((SKIPPED + kib))
        printf '%-52s %10s  %s\n' "$label" "$(human "$kib")" 'skipped: app is open'
        continue
    fi
    if [ "$CLEAN" -eq 1 ]; then
        days=$(printf '%s\n' "$TARGETS" | awk -F'|' -v i="$id" '$1 == i {print $4}')
        purge "$path" "$days"
        after=$(measure "$path" "$days")
        [ "$id" = ios-updates ] && after=0
        gone=$((kib - after)); [ "$gone" -ge 0 ] || gone=0
        [ "$gone" -le "$kib" ] || gone=$kib
        FREED=$((FREED + gone))
        printf '%-52s %10s  %s\n' "$label" "$(human "$kib")" "cleaned $(human "$gone")"
    else
        printf '%-52s %10s  %s\n' "$label" "$(human "$kib")" 'can be cleaned'
    fi
done <<EOF
$RESULTS
EOF

if [ -n "$BREW" ]; then
    if [ "$CLEAN" -eq 1 ]; then
        printf '\nHomebrew: removing old versions and downloads older than 30 days...\n'
        "$BREW" cleanup --prune=30 >/dev/null 2>&1 && printf '  done\n' || printf '  Homebrew cleanup reported a problem; nothing else was affected.\n'
    else
        printf '\nHomebrew is installed: --clean also runs "brew cleanup --prune=30".\n'
    fi
fi
if [ -n "$XCRUN" ]; then
    if [ "$CLEAN" -eq 1 ]; then
        "$XCRUN" simctl delete unavailable >/dev/null 2>&1 && printf 'Removed simulators for Xcode versions that are no longer installed.\n' || true
    else
        printf 'Xcode simulators found: --clean also removes simulators no installed Xcode can run.\n'
    fi
fi

if [ "$PRIVACY" -eq 1 ]; then
    if [ "$CLEAN" -eq 1 ]; then
        RECENTS="$AS/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments"
        if [ -d "$RECENTS" ] && inside_home "$RECENTS"; then
            find -x "$RECENTS" -type f -name '*.sfl*' -delete 2>/dev/null || true
        fi
        /usr/bin/qlmanage -r cache >/dev/null 2>&1 || true
        printf '\nCleared recent-document lists and the Quick Look thumbnail cache.\n'
    else
        printf '\n--privacy --clean clears recent-document lists and Quick Look thumbnails.\n'
    fi
fi

if [ -d "$HOME/.Trash" ]; then
    if [ ! -r "$HOME/.Trash" ] || ! ls "$HOME/.Trash" >/dev/null 2>&1; then
        printf '\nBin: macOS needs Full Disk Access for this app to read it; empty it from Finder.\n'
    elif [ "$EMPTY_TRASH" -eq 1 ] && [ "$CLEAN" -eq 1 ]; then
        find -x "$HOME/.Trash" -mindepth 1 -delete 2>/dev/null || true
        printf '\nBin emptied (%s).\n' "$(human "$TRASH_KIB")"
        FREED=$((FREED + TRASH_KIB))
    elif [ "${TRASH_KIB:-0}" -gt 0 ]; then
        printf '\nBin holds %s (emptied only with --clean --empty-trash).\n' "$(human "$TRASH_KIB")"
    fi
fi

READY=$((TOTAL - SKIPPED))
if [ "$CLEAN" -eq 1 ]; then
    printf '\nFreed about %s. %s was skipped because its app is open.\n' "$(human "$FREED")" "$(human "$SKIPPED")"
    printf 'Close those apps and run again to clean them too.\n'
else
    printf '\n%s can be cleaned now (%s more after closing open apps).\n' "$(human "$READY")" "$(human "$SKIPPED")"
    printf 'Run again with --clean to remove it. Add --empty-trash or --privacy for those extras.\n'
fi
