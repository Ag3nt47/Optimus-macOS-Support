#!/bin/sh
# Optimus app leftover finder for macOS (the Mac side of a full uninstaller).
#
#   (no option)          list files that belong to apps no longer installed
#   --app /path/X.app    list every file in your Library that belongs to X.app
#                        (what to remove after dragging X to the Bin)
#   --trash ID           move the leftovers of bundle ID to your Bin; refused
#                        while an app with that ID is installed
#
# Removing an app on macOS leaves its support files, caches, preferences and
# launch agents in ~/Library. This finds them by bundle identifier. Moving to
# the Bin is the only change it can make, and it can be undone from the Bin.
set -eu
. "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/lib.sh"
require_macos

MODE=orphans; APP=; ID=
while [ "$#" -gt 0 ]; do
    case "$1" in
        --app) [ "$#" -ge 2 ] || exit 2; MODE=app; APP=$2; shift 2 ;;
        --trash) [ "$#" -ge 2 ] || exit 2; MODE=trash; ID=$2; shift 2 ;;
        --help|-h) sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
done

L="$HOME/Library"
# Folders where apps keep per-app data, named after their bundle identifier.
PLACES="Application Support|Caches|Preferences|Saved Application State|HTTPStorages|WebKit|Logs|LaunchAgents|Application Scripts|Cookies"

bundle_id() { defaults read "$1/Contents/Info" CFBundleIdentifier 2>/dev/null || true; }

installed_ids() {
    for dir in /Applications /Applications/Utilities "$HOME/Applications" /System/Applications /System/Applications/Utilities; do
        [ -d "$dir" ] || continue
        for app in "$dir"/*.app "$dir"/*/*.app; do
            [ -d "$app" ] && bundle_id "$app"
        done
    done | tr 'A-Z' 'a-z' | sort -u
}

# entries_for ID -> every path in the per-app folders named after ID.
entries_for() {
    want=$(printf '%s' "$1" | tr 'A-Z' 'a-z')
    old_ifs=$IFS; IFS='|'
    for place in $PLACES; do
        IFS=$old_ifs
        [ -d "$L/$place" ] || continue
        for entry in "$L/$place"/*; do
            [ -e "$entry" ] || continue
            base=$(basename "$entry" | tr 'A-Z' 'a-z')
            base=${base%.plist}; base=${base%.savedstate}; base=${base%.binarycookies}
            case "$base" in "$want"|"$want".*) printf '%s\n' "$entry" ;; esac
        done
    done
    IFS=$old_ifs
}

valid_id() { printf '%s' "$1" | LC_ALL=C grep -Eq '^[A-Za-z0-9-]+(\.[A-Za-z0-9_-]+){2,}$'; }

if [ "$MODE" = app ]; then
    [ -d "$APP" ] || { printf 'Not an app: %s\n' "$APP" >&2; exit 2; }
    ID=$(bundle_id "$APP")
    [ -n "$ID" ] || { printf 'No bundle identifier in %s\n' "$APP" >&2; exit 2; }
    printf 'Files in your Library for %s (%s)\n' "$(basename "$APP")" "$ID"
    total=0
    entries=$(entries_for "$ID")
    if [ -z "$entries" ]; then printf '  (none)\n'; exit 0; fi
    while IFS= read -r entry; do
        kib=$(kib_of "$entry"); total=$((total + kib))
        printf '  %10s  %s\n' "$(human "$kib")" "$entry"
    done <<EOF
$entries
EOF
    printf 'Total: %s. After moving the app to the Bin, run: %s --trash %s\n' "$(human "$total")" "$0" "$ID"
    exit 0
fi

if [ "$MODE" = trash ]; then
    valid_id "$ID" || { printf 'Not a bundle identifier: %s\n' "$ID" >&2; exit 2; }
    case "$(printf '%s' "$ID" | tr 'A-Z' 'a-z')" in com.apple.*|io.github.ag3nt47.*) printf '%s\n' 'Refusing Apple and Optimus identifiers.' >&2; exit 2 ;; esac
    if installed_ids | grep -qxF -- "$(printf '%s' "$ID" | tr 'A-Z' 'a-z')"; then
        printf 'An app with identifier %s is still installed. Move it to the Bin first.\n' "$ID" >&2
        exit 1
    fi
    entries=$(entries_for "$ID")
    [ -n "$entries" ] || { printf 'No leftovers for %s.\n' "$ID"; exit 0; }
    mkdir -p "$HOME/.Trash" 2>/dev/null || true
    moved=0; failed=0
    while IFS= read -r entry; do
        inside_home "$entry" || continue
        case "$entry" in */LaunchAgents/*) launchctl unload "$entry" >/dev/null 2>&1 || true ;; esac
        dest="$HOME/.Trash/$(basename "$entry")"
        [ -e "$dest" ] && dest="$dest $(date +%Y%m%d-%H%M%S)-$$"
        if mv -- "$entry" "$dest" 2>/dev/null; then moved=$((moved + 1)); else failed=$((failed + 1)); fi
    done <<EOF
$entries
EOF
    printf 'Moved %s item(s) for %s to the Bin.' "$moved" "$ID"
    [ "$failed" -eq 0 ] || printf ' %s item(s) could not be moved (macOS may need Full Disk Access for this app).' "$failed"
    printf '\n'
    [ "$failed" -eq 0 ]
    exit
fi

printf 'Optimus app leftover finder (read-only)\n'
INSTALLED=$(installed_ids)
WORK=$(mktemp -d "${TMPDIR:-/tmp}/optimus-leftovers.XXXXXXXX")
trap 'rm -rf -- "$WORK"' EXIT
printf '%s\n' "$INSTALLED" > "$WORK/installed"
old_ifs=$IFS; IFS='|'
for place in $PLACES; do
    IFS=$old_ifs
    [ -d "$L/$place" ] || continue
    for entry in "$L/$place"/*; do
        [ -e "$entry" ] || continue
        base=$(basename "$entry")
        base=${base%.plist}; base=${base%.savedState}; base=${base%.binarycookies}
        valid_id "$base" || continue
        lower=$(printf '%s' "$base" | tr 'A-Z' 'a-z')
        case "$lower" in com.apple.*|io.github.ag3nt47.*|*.helper|*.agent|*.plist) continue ;; esac
        printf '%s\t%s\n' "$lower" "$entry"
    done
done > "$WORK/entries"
IFS=$old_ifs

# A folder belongs to an installed app when its identifier equals, or starts
# with, an installed bundle identifier (helpers and extensions included).
awk -F'\t' 'NR == FNR { if ($0 != "") have[$0] = 1; next }
    {
        id = $1; owned = 0; n = split(id, part, ".")
        prefix = part[1]
        for (i = 2; i <= n; i++) { prefix = prefix "." part[i]; if (prefix in have) { owned = 1; break } }
        if (!owned) print
    }' "$WORK/installed" "$WORK/entries" | sort > "$WORK/orphans"

if [ ! -s "$WORK/orphans" ]; then
    printf '\nNo leftovers found from removed apps.\n'
    exit 0
fi
printf '\nPossible leftovers of apps that are no longer in Applications\n'
printf '%-48s %10s  %s\n' 'Bundle identifier' 'Size' 'Location'
total=0
while IFS="$(printf '\t')" read -r id entry; do
    kib=$(kib_of "$entry"); total=$((total + kib))
    printf '%-48s %10s  %s\n' "$id" "$(human "$kib")" "${entry#"$L"/}"
done < "$WORK/orphans"
printf '\nTotal: %s.\n' "$(human "$total")"
printf '%s\n' 'Some entries belong to command-line tools or apps installed elsewhere; check before removing.'
printf 'To move one app'"'"'s leftovers to the Bin: %s --trash BUNDLE.ID\n' "$0"
