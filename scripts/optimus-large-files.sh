#!/bin/sh
# Optimus space finder for macOS: where your disk space went.
#
#   --top N        how many large files to list (default 25)
#   --min-mib M    smallest file to list, in MiB (default 250)
#   --path DIR     folder to search (default: your home folder)
#
# Lists the largest folders in your home, the largest files, old installer
# disk images and archives in Downloads, and iOS backups. Read-only: nothing
# is moved or deleted; decide in Finder what to keep.
set -eu
. "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/lib.sh"
require_macos

TOP=25; MIN_MIB=250; ROOT=$HOME
while [ "$#" -gt 0 ]; do
    case "$1" in
        --top) [ "$#" -ge 2 ] || exit 2; TOP=$2; shift 2 ;;
        --min-mib) [ "$#" -ge 2 ] || exit 2; MIN_MIB=$2; shift 2 ;;
        --path) [ "$#" -ge 2 ] || exit 2; ROOT=$2; shift 2 ;;
        --help|-h) sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
done
case "$TOP" in ''|*[!0-9]*) printf '%s\n' '--top needs a number.' >&2; exit 2 ;; esac
case "$MIN_MIB" in ''|*[!0-9]*) printf '%s\n' '--min-mib needs a number.' >&2; exit 2 ;; esac
[ -d "$ROOT" ] || { printf 'Not a folder: %s\n' "$ROOT" >&2; exit 2; }

printf 'Optimus space finder (read-only)\n'
df -h / 2>/dev/null | awk 'NR == 2 {printf "Startup disk: %s free of %s\n", $4, $2}'

printf '\nLargest folders in %s\n' "$ROOT"
du -skx "$ROOT"/* "$ROOT"/.[!.]* 2>/dev/null | sort -rn | head -n 12 | while read -r kib path; do
    printf '  %10s  %s\n' "$(human "$kib")" "$path"
done
if [ "$ROOT" = "$HOME" ] && [ -d "$HOME/Library" ]; then
    printf '\nLargest folders in ~/Library\n'
    du -skx "$HOME/Library"/* 2>/dev/null | sort -rn | head -n 8 | while read -r kib path; do
        printf '  %10s  %s\n' "$(human "$kib")" "$path"
    done
fi

printf '\nFiles larger than %s MiB\n' "$MIN_MIB"
find -x "$ROOT" \( -name '*.photoslibrary' -o -name '*.app' -o -name '.Trash' -o -name 'node_modules' -o -name '.git' \) -prune \
    -o -type f -size +"$((MIN_MIB * 2048))" -print0 2>/dev/null |
    xargs -0 stat -f '%z %m %N' 2>/dev/null | sort -rn | head -n "$TOP" | while read -r bytes mtime path; do
        printf '  %10s  %s  %s\n' "$(human "$((bytes / 1024))")" "$(date -r "$mtime" +%Y-%m-%d)" "$path"
    done

if [ -d "$HOME/Downloads" ]; then
    printf '\nInstallers and archives in Downloads older than 30 days\n'
    found=$(find -x "$HOME/Downloads" -maxdepth 2 -type f -mtime +30 \( -iname '*.dmg' -o -iname '*.pkg' -o -iname '*.iso' \
        -o -iname '*.zip' -o -iname '*.xip' -o -iname '*.tar.gz' -o -iname '*.tgz' -o -iname '*.7z' -o -iname '*.rar' \) -print0 2>/dev/null |
        xargs -0 stat -f '%z %N' 2>/dev/null | sort -rn || true)
    if [ -n "$found" ]; then
        printf '%s\n' "$found" | head -n 20 | while read -r bytes path; do
            printf '  %10s  %s\n' "$(human "$((bytes / 1024))")" "$path"
        done
        printf '  Total: %s\n' "$(human "$(printf '%s\n' "$found" | awk '{s += $1} END {printf "%d", s / 1024}')")"
    else
        printf '  (none)\n'
    fi
fi

BACKUPS="$HOME/Library/Application Support/MobileSync/Backup"
if [ -d "$BACKUPS" ]; then
    printf '\niPhone and iPad backups on this Mac\n'
    if ls "$BACKUPS" >/dev/null 2>&1; then
        for b in "$BACKUPS"/*; do
            [ -d "$b" ] || continue
            printf '  %10s  last changed %s\n' "$(human "$(kib_of "$b")")" "$(date -r "$(stat -f %m "$b")" +%Y-%m-%d)"
        done
        printf '  Manage them in Finder: select the device, then Manage Backups.\n'
    else
        printf '  macOS needs Full Disk Access for this app to measure them; see Finder > device > Manage Backups.\n'
    fi
fi
SNAPSHOTS=$(tmutil listlocalsnapshots / 2>/dev/null | grep -c 'com.apple' || true)
if [ "${SNAPSHOTS:-0}" -gt 0 ]; then
    printf '\nTime Machine keeps %s local snapshot(s); macOS deletes them automatically when space runs low.\n' "$SNAPSHOTS"
fi
printf '\nNothing was changed. Optimus deep clean (optimus-mac-cleanup.sh) handles caches and logs.\n'
