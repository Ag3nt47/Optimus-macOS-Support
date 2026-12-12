#!/bin/sh
# Optimus duplicate finder for macOS. Read-only.
#
#   --path DIR       folder to search; repeatable (default: Desktop,
#                    Documents, Downloads, Movies, Music and Pictures)
#   --min-mib M      ignore files smaller than M MiB (default 1)
#
# Files are grouped by size, then compared by SHA-256, so only identical
# content is reported. App bundles, Photos and Music libraries, iCloud
# placeholders, .git and node_modules are skipped. Nothing is deleted:
# choose in Finder which copy to keep.
set -eu
. "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/lib.sh"
require_macos

MIN_MIB=1
WORK=$(mktemp -d "${TMPDIR:-/tmp}/optimus-duplicates.XXXXXXXX")
trap 'rm -rf -- "$WORK"' EXIT
: > "$WORK/roots"
while [ "$#" -gt 0 ]; do
    case "$1" in
        --path) [ "$#" -ge 2 ] || exit 2; printf '%s\n' "$2" >> "$WORK/roots"; shift 2 ;;
        --min-mib) [ "$#" -ge 2 ] || exit 2; MIN_MIB=$2; shift 2 ;;
        --help|-h) sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
done
case "$MIN_MIB" in ''|*[!0-9]*) printf '%s\n' '--min-mib needs a number.' >&2; exit 2 ;; esac
if [ ! -s "$WORK/roots" ]; then
    for d in Desktop Documents Downloads Movies Music Pictures; do
        [ -d "$HOME/$d" ] && printf '%s\n' "$HOME/$d" >> "$WORK/roots"
    done
fi

printf 'Optimus duplicate finder (read-only)\n'
while IFS= read -r root; do
    [ -d "$root" ] || continue
    find -x "$root" \( -name '*.app' -o -name '*.photoslibrary' -o -name '*.musiclibrary' -o -name '*.tvlibrary' \
        -o -name '.git' -o -name 'node_modules' -o -name '.Trash' \) -prune \
        -o -type f ! -name '*.icloud' ! -name '.DS_Store' -size +"$((MIN_MIB * 2048 - 1))" -print0 2>/dev/null
done < "$WORK/roots" | xargs -0 stat -f '%z	%N' 2>/dev/null | sort -n > "$WORK/sized" || true

# Keep only sizes that occur more than once, then hash those files.
awk -F'\t' '{ count[$1]++; line[NR] = $0; size[NR] = $1 } END { for (i = 1; i <= NR; i++) if (count[size[i]] > 1) print line[i] }' \
    "$WORK/sized" > "$WORK/candidates"
: > "$WORK/hashed"
while IFS="$(printf '\t')" read -r size path; do
    digest=$(shasum -a 256 -- "$path" 2>/dev/null | cut -d' ' -f1) || continue
    [ -n "$digest" ] && printf '%s\t%s\t%s\n' "$digest" "$size" "$path" >> "$WORK/hashed"
done < "$WORK/candidates"

sort "$WORK/hashed" | awk -F'\t' '
    function flush() {
        if (n > 1) {
            groups++; wasted += size * (n - 1)
            printf "\n%d copies, %.1f MB each\n", n, size / 1e6
            for (i = 1; i <= n; i++) printf "  %s\n", p[i]
        }
    }
    $1 != last { flush(); n = 0; last = $1 }
    { size = $2; p[++n] = $3 }
    END {
        flush()
        if (groups) printf "\n%d duplicate group(s); removing the extra copies would free %.1f MB.\n", groups, wasted / 1e6
        else print "\nNo duplicate files found."
    }'
printf 'Nothing was changed.\n'
