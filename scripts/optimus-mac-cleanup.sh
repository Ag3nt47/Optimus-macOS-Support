#!/bin/sh
# Optimus Mac deep clean: the macOS counterpart of a CCleaner-style sweep.
#
# Default is a SCAN: it measures every location and changes nothing.
#   --clean            remove what the scan lists as safe to remove
#   --empty-trash      also empty your Bin (~/.Trash); never implied by --clean
#   --privacy          also clear recent-documents lists and Quick Look thumbnails
#   --old-installers   also move "Install macOS ..." apps in /Applications to the Bin
#   --old-downloads    also move .dmg/.pkg/.iso/.xip files in Downloads that are
#                      older than 90 days to the Bin
#   --font-cache       also reset your user font cache (rebuilt at next sign-in)
#   --all-extras       every extra above except --empty-trash
#   --json             print the scan as JSON (for Optimus)
#
# Every cleaned location is inside your home folder and holds rebuildable data
# (caches, logs, build products, saved downloads of updates and installers).
# Documents, photos, mail, passwords, bookmarks, cookies, history and app
# settings are never touched. A location whose app is running is skipped.
# Extras that remove files you might want move them to the Bin, so they can be
# put back. Nothing asks for administrator rights.
set -eu
. "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/lib.sh"
require_macos

CLEAN=0; EMPTY_TRASH=0; PRIVACY=0; JSON=0; INSTALLERS=0; DOWNLOADS=0; FONTS=0
while [ "$#" -gt 0 ]; do
    case "$1" in
        --clean) CLEAN=1; shift ;;
        --empty-trash) EMPTY_TRASH=1; shift ;;
        --privacy) PRIVACY=1; shift ;;
        --old-installers) INSTALLERS=1; shift ;;
        --old-downloads) DOWNLOADS=1; shift ;;
        --font-cache) FONTS=1; shift ;;
        --all-extras) PRIVACY=1; INSTALLERS=1; DOWNLOADS=1; FONTS=1; shift ;;
        --json) JSON=1; shift ;;
        --help|-h) sed -n '2,21p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
done
[ "$JSON" -eq 0 ] || [ "$CLEAN" -eq 0 ] || { printf '%s\n' '--json is for scans only.' >&2; exit 2; }

L="$HOME/Library"
C="$L/Caches"
AS="$L/Application Support"
DEV="$L/Developer"
JB='idea,pycharm,webstorm,goland,clion,phpstorm,rubymine,rider,datagrip,rustrover,fleet'
ADOBE='Adobe Premiere Pro*,Adobe After Effects*,Adobe Media Encoder*,Adobe Audition*,Adobe Premiere Rush*'

# Target table: id | label | path | min age in days | blocking processes | file pattern
# Age 0 = every file; otherwise only files not modified for that many days.
# Blocking processes are separated by commas; a name ending in * matches any
# running program whose path contains that text (for versioned app names).
# A file pattern limits the row to matching files (for example *.ipsw).
TARGETS=$(cat <<EOF
user-caches|App caches (older than 3 days)|$C|3||
user-logs|App logs (older than 7 days)|$L/Logs|7||
crash-reporter|Crash reporter data (older than 30 days)|$AS/CrashReporter|30||
safari-cache|Safari cache|$C/com.apple.Safari|0|Safari|
chrome-cache|Google Chrome cache|$C/Google/Chrome|0|Google Chrome|
edge-cache|Microsoft Edge cache|$C/Microsoft Edge|0|Microsoft Edge|
brave-cache|Brave cache|$C/BraveSoftware|0|Brave Browser|
firefox-cache|Firefox cache|$C/Firefox|0|firefox|
arc-cache|Arc cache|$C/Arc|0|Arc|
opera-cache|Opera cache|$C/com.operasoftware.Opera|0|Opera|
vivaldi-cache|Vivaldi cache|$C/Vivaldi|0|Vivaldi|
slack-cache|Slack cache|$AS/Slack/Cache|0|Slack|
slack-sw-cache|Slack service-worker cache|$AS/Slack/Service Worker/CacheStorage|0|Slack|
discord-cache|Discord cache|$AS/discord/Cache|0|Discord|
discord-code-cache|Discord code cache|$AS/discord/Code Cache|0|Discord|
teams-classic-cache|Microsoft Teams (classic) cache|$AS/Microsoft/Teams/Cache|0|Microsoft Teams|
notion-cache|Notion cache|$AS/Notion/Cache|0|Notion|
notion-code-cache|Notion code cache|$AS/Notion/Code Cache|0|Notion|
obsidian-cache|Obsidian cache|$AS/obsidian/Cache|0|Obsidian|
postman-cache|Postman cache|$AS/Postman/Cache|0|Postman|
claude-cache|Claude desktop cache|$AS/Claude/Cache|0|Claude|
vscode-cache|VS Code cache|$AS/Code/Cache|0|Electron,Code|
vscode-cached-data|VS Code compiled-code cache|$AS/Code/CachedData|7|Electron,Code|
vscode-vsix|VS Code extension downloads|$AS/Code/CachedExtensionVSIXs|0|Electron,Code|
cursor-cache|Cursor cache|$AS/Cursor/Cache|0|Cursor|
cursor-cached-data|Cursor compiled-code cache|$AS/Cursor/CachedData|7|Cursor|
spotify-cache|Spotify cache|$C/com.spotify.client|0|Spotify|
steam-appcache|Steam app cache|$AS/Steam/appcache|0|steam_osx|
adobe-media-cache|Adobe media cache files|$AS/Adobe/Common/Media Cache Files|0|$ADOBE|
adobe-media-db|Adobe media cache database|$AS/Adobe/Common/Media Cache|0|$ADOBE|
xcode-derived|Xcode DerivedData|$DEV/Xcode/DerivedData|0|Xcode|
xcode-cache|Xcode cache|$C/com.apple.dt.Xcode|0|Xcode|
xcode-docs|Xcode documentation cache|$DEV/Xcode/DocumentationCache|0|Xcode|
xcode-device-logs|Xcode device logs|$DEV/Xcode/iOS Device Logs|0|Xcode|
xcode-previews|SwiftUI preview data|$DEV/Xcode/UserData/Previews|0|Xcode|
xcode-products|Xcode Products|$DEV/Xcode/Products|0|Xcode|
xcode-device-support|iOS device support files (older than 90 days)|$DEV/Xcode/iOS DeviceSupport|90|Xcode|
xcode-watch-support|watchOS device support files (older than 90 days)|$DEV/Xcode/watchOS DeviceSupport|90|Xcode|
simulator-caches|Simulator caches|$DEV/CoreSimulator/Caches|0|Simulator|
swiftpm-cache|Swift Package Manager cache|$C/org.swift.swiftpm|0|Xcode,swift-build|
carthage-cache|Carthage cache|$C/org.carthage.CarthageKit|0|carthage|
jetbrains-cache|JetBrains IDE caches|$C/JetBrains|0|$JB|
android-cache|Android SDK download cache|$HOME/.android/cache|0|studio|
npm-cache|npm cache|$HOME/.npm/_cacache|0|node|
yarn-cache|Yarn cache|$C/Yarn|0||
pnpm-cache|pnpm metadata cache|$C/pnpm|0||
bun-cache|Bun install cache|$HOME/.bun/install/cache|0|bun|
deno-cache|Deno cache|$C/deno|0|deno|
cocoapods-cache|CocoaPods cache|$C/CocoaPods|0|pod|
gradle-cache|Gradle caches (older than 30 days)|$HOME/.gradle/caches|30|java|
cargo-cache|Cargo download cache|$HOME/.cargo/registry/cache|0|cargo|
cargo-src|Cargo extracted sources (older than 30 days)|$HOME/.cargo/registry/src|30|cargo|
go-build-cache|Go build cache|$C/go-build|0|go|
pip-cache|pip cache|$C/pip|0|pip|
uv-cache|uv cache|$HOME/.cache/uv|0|uv|
poetry-cache|Poetry cache|$C/pypoetry|0|poetry|
composer-cache|Composer cache|$C/composer|0|composer|
ios-updates|Downloaded iPhone/iPad updates (.ipsw)|$L/iTunes|0|Music|*.ipsw
ios-apps|Old iOS app downloads (.ipa)|$HOME/Music/iTunes/iTunes Media/Mobile Applications|0|Music|*.ipa
EOF
)

# Skip the generic sweep inside folders that have their own row, Apple
# folders macOS manages itself, and Optimus's own data.
CACHE_EXCLUDES='com.apple.* Google Microsoft?Edge BraveSoftware Firefox Arc com.operasoftware.Opera Vivaldi Yarn pnpm CocoaPods go-build pip composer com.spotify.client Homebrew Optimus CloudKit org.swift.swiftpm org.carthage.CarthageKit JetBrains pypoetry deno'

# Positional arguments for find that leave out CACHE_EXCLUDES (no globbing).
cache_exclusions() {
    set -f
    for pattern in $CACHE_EXCLUDES; do
        printf '%s\n' "$C/$pattern"
    done
    set +f
}

# eligible PATH AGE PATTERN ACTION -> runs find's ACTION (-print0 or -delete)
# on exactly the files the row may remove.
eligible() {
    path=$1; age=$2; pattern=$3; action=$4
    set --
    [ "$age" -eq 0 ] || set -- -mtime +"$age"
    [ -z "$pattern" ] || set -- "$@" -name "$pattern"
    if [ "$path" = "$C" ]; then
        while IFS= read -r excluded; do set -- "$@" ! -path "$excluded" ! -path "$excluded/*"; done <<LIST
$(cache_exclusions)
LIST
    fi
    find -x "$path" -type f "$@" "$action" 2>/dev/null
}

measure() {  # measure PATH AGE PATTERN -> KiB eligible for removal
    [ -d "$1" ] && inside_home "$1" || { printf '0'; return; }
    eligible "$1" "$2" "$3" -print0 | xargs -0 stat -f %b 2>/dev/null | awk '{s += $1} END {printf "%d", s / 2}'
}

purge() {  # purge PATH AGE PATTERN -> removes eligible files; prints nothing
    path=$1
    [ -d "$path" ] && inside_home "$path" || return 0
    case "$path" in "$HOME"|"$L"|"$AS"|"$DEV"|"$HOME/Music"|"$HOME/.cache") return 0 ;; esac
    if [ "$2" -eq 0 ] && [ -z "$3" ] && [ "$path" != "$C" ]; then
        find -x "$path" -mindepth 1 -delete 2>/dev/null || true
        return 0
    fi
    eligible "$path" "$2" "$3" -delete || true
    # Remove folders the sweep emptied; top-level cache folders stay.
    if [ "$path" = "$C" ]; then
        find -x "$path" -mindepth 2 -type d -empty -delete 2>/dev/null || true
    else
        find -x "$path" -mindepth 1 -type d -empty -delete 2>/dev/null || true
    fi
}

blocked() {  # blocked "A,B*,C" -> success when any listed program is running
    old_ifs=$IFS; IFS=,
    set -f
    # shellcheck disable=SC2086
    set -- $1
    set +f
    IFS=$old_ifs
    for name in "$@"; do
        case "$name" in
            '') ;;
            *'*') pgrep -qf -- "${name%\*}" 2>/dev/null && return 0 ;;
            *) app_running "$name" && return 0 ;;
        esac
    done
    return 1
}

# to_bin PATH -> moves PATH to your Bin (Finder first, so "Put Back" works).
to_bin() {
    if [ -x /usr/bin/osascript ] && [ -z "${SSH_CONNECTION:-}" ] &&
        /usr/bin/osascript - "$1" >/dev/null 2>&1 <<'APPLESCRIPT'
on run argv
    tell application "Finder" to delete (POSIX file (item 1 of argv) as alias)
end run
APPLESCRIPT
    then
        return 0
    fi
    mkdir -p "$HOME/.Trash" 2>/dev/null || true
    dest="$HOME/.Trash/$(basename "$1")"
    [ ! -e "$dest" ] || dest="$dest $(date +%Y%m%d-%H%M%S)-$$"
    mv -- "$1" "$dest" 2>/dev/null
}

TOTAL=0; FREED=0; SKIPPED=0
TAB="$(printf '\t')"
RESULTS=$(printf '%s\n' "$TARGETS" | while IFS='|' read -r id label path age procs pattern; do
    [ -n "$id" ] || continue
    [ -e "$path" ] || continue
    kib=$(measure "$path" "$age" "$pattern")
    [ "${kib:-0}" -gt 0 ] || continue
    state=ready
    if [ -n "$procs" ] && blocked "$procs"; then state=in-use; fi
    printf '%s%s%s%s%s%s%s%s%s\n' "$id" "$TAB" "$label" "$TAB" "$path" "$TAB" "$kib" "$TAB" "$state"
done)

# Tools that clean their own caches.
BREW=
for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do [ -x "$b" ] && BREW=$b && break; done
XCRUN=
if [ -x /usr/bin/xcrun ] && /usr/bin/xcode-select -p >/dev/null 2>&1 && [ -d "$DEV/CoreSimulator/Devices" ]; then XCRUN=/usr/bin/xcrun; fi
CONDA=
for c in "$HOME/miniconda3/bin/conda" "$HOME/miniforge3/bin/conda" "$HOME/anaconda3/bin/conda" \
         "$HOME/opt/miniconda3/bin/conda" "$HOME/opt/anaconda3/bin/conda" "$HOME/mambaforge/bin/conda" \
         /opt/homebrew/Caskroom/miniconda/base/bin/conda /opt/homebrew/Caskroom/miniforge/base/bin/conda; do
    [ -x "$c" ] && CONDA=$c && break
done
TRASH_KIB=0
[ -d "$HOME/.Trash" ] && TRASH_KIB=$(kib_of "$HOME/.Trash")

# Old macOS installers (each 12+ GB) in /Applications.
INSTALLER_LIST=$(for app in /Applications/Install\ macOS*.app /Applications/Install\ OS\ X*.app; do
    [ -d "$app" ] && [ ! -L "$app" ] && printf '%s\n' "$app"
done || true)
INSTALLER_KIB=0
if [ -n "$INSTALLER_LIST" ]; then
    INSTALLER_KIB=$(printf '%s\n' "$INSTALLER_LIST" | while IFS= read -r app; do kib_of "$app"; printf '\n'; done | awk '{s += $1} END {printf "%d", s}')
fi
# Disk images and installer packages in Downloads not touched for 90 days.
DOWNLOAD_LIST=
if [ -d "$HOME/Downloads" ]; then
    DOWNLOAD_LIST=$(find -x "$HOME/Downloads" -maxdepth 2 -type f -mtime +90 \( -iname '*.dmg' -o -iname '*.pkg' \
        -o -iname '*.mpkg' -o -iname '*.iso' -o -iname '*.xip' \) 2>/dev/null || true)
fi
DOWNLOAD_KIB=0
if [ -n "$DOWNLOAD_LIST" ]; then
    DOWNLOAD_KIB=$(printf '%s\n' "$DOWNLOAD_LIST" | tr '\n' '\0' | xargs -0 stat -f %b 2>/dev/null | awk '{s += $1} END {printf "%d", s / 2}')
fi
# Damaged preference files make apps forget settings or crash at launch.
BROKEN_PLISTS=$(for plist in "$L/Preferences"/*.plist; do
    [ -f "$plist" ] && ! plutil -lint -s "$plist" >/dev/null 2>&1 && printf '%s\n' "$plist"
done || true)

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
    printf '],"reclaimable_kib":%s,"trash_kib":%s,"old_installers_kib":%s,"old_downloads_kib":%s,' \
        "$total" "${TRASH_KIB:-0}" "$INSTALLER_KIB" "${DOWNLOAD_KIB:-0}"
    printf '"broken_preferences":%s,"homebrew":%s,"simulators":%s,"conda":%s}\n' \
        "$(printf '%s' "$BROKEN_PLISTS" | grep -c . || true)" \
        "$([ -n "$BREW" ] && printf true || printf false)" \
        "$([ -n "$XCRUN" ] && printf true || printf false)" \
        "$([ -n "$CONDA" ] && printf true || printf false)"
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
        row=$(printf '%s\n' "$TARGETS" | awk -F'|' -v i="$id" '$1 == i {print $4 "|" $6; exit}')
        days=${row%%|*}; pattern=${row#*|}
        purge "$path" "$days" "$pattern"
        after=$(measure "$path" "$days" "$pattern")
        gone=$((kib - after)); [ "$gone" -ge 0 ] || gone=0
        FREED=$((FREED + gone))
        printf '%-52s %10s  %s\n' "$label" "$(human "$kib")" "cleaned $(human "$gone")"
    else
        printf '%-52s %10s  %s\n' "$label" "$(human "$kib")" 'can be cleaned'
    fi
done <<EOF
$RESULTS
EOF

printf '\nMac tools\n'
if [ -n "$BREW" ]; then
    if [ "$CLEAN" -eq 1 ]; then
        "$BREW" cleanup --prune=30 >/dev/null 2>&1 && printf '  Homebrew: removed old versions and downloads older than 30 days.\n' \
            || printf '  Homebrew cleanup reported a problem; nothing else was affected.\n'
    else
        printf '  Homebrew: --clean runs "brew cleanup --prune=30" (old versions and downloads).\n'
    fi
fi
if [ -n "$XCRUN" ]; then
    if [ "$CLEAN" -eq 1 ]; then
        "$XCRUN" simctl delete unavailable >/dev/null 2>&1 && printf '  Simulators: removed devices no installed Xcode can run.\n' || true
    else
        printf '  Simulators: --clean removes devices no installed Xcode can run.\n'
    fi
fi
if [ -n "$CONDA" ]; then
    if [ "$CLEAN" -eq 1 ]; then
        "$CONDA" clean --all --yes --quiet >/dev/null 2>&1 && printf '  Conda: removed unused packages and downloaded tarballs.\n' || true
    else
        printf '  Conda: --clean runs "conda clean --all" (unused packages; environments are kept).\n'
    fi
fi
[ -n "$BREW$XCRUN$CONDA" ] || printf '  (no Homebrew, Xcode simulators or Conda found)\n'

printf '\nExtras (each only when you ask)\n'
if [ -n "$INSTALLER_LIST" ]; then
    if [ "$INSTALLERS" -eq 1 ] && [ "$CLEAN" -eq 1 ]; then
        printf '%s\n' "$INSTALLER_LIST" | while IFS= read -r app; do
            if to_bin "$app"; then printf '  Moved to the Bin: %s\n' "$app"
            else printf '  Could not move %s; drag it to the Bin in Finder.\n' "$app"; fi
        done
        FREED=$((FREED + INSTALLER_KIB))
    else
        printf '  Old macOS installers in /Applications: %s (--old-installers moves them to the Bin)\n' "$(human "$INSTALLER_KIB")"
        printf '%s\n' "$INSTALLER_LIST" | sed 's/^/    /'
    fi
fi
if [ -n "$DOWNLOAD_LIST" ]; then
    if [ "$DOWNLOADS" -eq 1 ] && [ "$CLEAN" -eq 1 ]; then
        moved=0
        while IFS= read -r file; do
            inside_home "$file" && to_bin "$file" && moved=$((moved + 1))
        done <<EOF
$DOWNLOAD_LIST
EOF
        printf '  Moved %s old disk image(s) and installer(s) from Downloads to the Bin (%s).\n' "$moved" "$(human "$DOWNLOAD_KIB")"
        FREED=$((FREED + DOWNLOAD_KIB))
    else
        printf '  Disk images and installers in Downloads older than 90 days: %s (--old-downloads)\n' "$(human "$DOWNLOAD_KIB")"
    fi
fi
if [ "$PRIVACY" -eq 1 ] && [ "$CLEAN" -eq 1 ]; then
    RECENTS="$AS/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments"
    if [ -d "$RECENTS" ] && inside_home "$RECENTS"; then
        find -x "$RECENTS" -type f -name '*.sfl*' -delete 2>/dev/null || true
    fi
    /usr/bin/qlmanage -r cache >/dev/null 2>&1 || true
    printf '  Cleared recent-document lists and the Quick Look thumbnail cache.\n'
else
    printf '  Recent-document lists and Quick Look thumbnails (--privacy)\n'
fi
if [ "$FONTS" -eq 1 ] && [ "$CLEAN" -eq 1 ]; then
    if [ -x /usr/bin/atsutil ] && /usr/bin/atsutil databases -removeUser >/dev/null 2>&1; then
        printf '  Reset your font cache; it is rebuilt when you next sign in.\n'
    else
        printf '  The font cache could not be reset on this macOS version.\n'
    fi
else
    printf '  User font cache, which fixes garbled or missing fonts (--font-cache)\n'
fi
if [ -d "$HOME/.Trash" ]; then
    if [ ! -r "$HOME/.Trash" ] || ! ls "$HOME/.Trash" >/dev/null 2>&1; then
        printf '  Bin: macOS needs Full Disk Access for this app to read it; empty it from Finder.\n'
    elif [ "$EMPTY_TRASH" -eq 1 ] && [ "$CLEAN" -eq 1 ]; then
        find -x "$HOME/.Trash" -mindepth 1 -delete 2>/dev/null || true
        printf '  Bin emptied (%s).\n' "$(human "$TRASH_KIB")"
        FREED=$((FREED + TRASH_KIB))
    elif [ "${TRASH_KIB:-0}" -gt 0 ]; then
        printf '  Bin holds %s (--empty-trash)\n' "$(human "$TRASH_KIB")"
    fi
fi

if [ -n "$BROKEN_PLISTS" ]; then
    printf '\nDamaged preference files (an app may forget settings or fail to open)\n'
    printf '%s\n' "$BROKEN_PLISTS" | sed 's/^/  /'
    printf '  Quit the app and move its file to the Bin; the app creates a fresh one.\n'
fi

READY=$((TOTAL - SKIPPED))
if [ "$CLEAN" -eq 1 ]; then
    printf '\nFreed about %s. %s was skipped because its app is open.\n' "$(human "$FREED")" "$(human "$SKIPPED")"
    printf 'Close those apps and run again to clean them too.\n'
else
    printf '\n%s can be cleaned now (%s more after closing open apps).\n' "$(human "$READY")" "$(human "$SKIPPED")"
    printf 'Run again with --clean to remove it. Add extras with the options above, or --all-extras.\n'
fi
