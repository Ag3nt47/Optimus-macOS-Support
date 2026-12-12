#!/bin/sh
# Shared helpers for the Optimus macOS support scripts.
# POSIX sh (bash 3.2 compatible) so every script runs on older macOS too.
# Sourced, never executed. No helper requests elevation.

PATH=/usr/bin:/bin:/usr/sbin:/sbin
export PATH

require_macos() {
    if [ "$(uname -s)" != Darwin ]; then
        printf '%s\n' 'This script is for macOS.' >&2
        exit 1
    fi
    if [ "$(id -u)" -eq 0 ]; then
        printf '%s\n' 'Run this as your normal account, not as root.' >&2
        exit 1
    fi
}

macos_version() { sw_vers -productVersion 2>/dev/null || printf '0.0'; }
macos_major() { macos_version | cut -d. -f1; }
macos_minor() { macos_version | cut -d. -f2; }

# find_optimus [explicit path] -> prints the Optimus executable or fails.
find_optimus() {
    if [ -n "${1:-}" ]; then
        case "$1" in /*) ;; *) printf '%s\n' 'Supply an absolute path to the Optimus executable.' >&2; return 1 ;; esac
        if [ -L "$1" ] || [ ! -f "$1" ] || [ ! -x "$1" ]; then
            printf '%s\n' 'The Optimus executable must be an ordinary executable file.' >&2
            return 1
        fi
        printf '%s\n' "$1"
        return 0
    fi
    for candidate in \
        "$HOME/Applications/Optimus.app/Contents/MacOS/Optimus" \
        "/Applications/Optimus.app/Contents/MacOS/Optimus"; do
        if [ -f "$candidate" ] && [ -x "$candidate" ] && [ ! -L "$candidate" ]; then
            printf '%s\n' "$candidate"
            return 0
        fi
    done
    printf '%s\n' 'Optimus.app was not found in ~/Applications or /Applications. Use --executable PATH.' >&2
    return 1
}

# new_report_dir BASE_NAME [parent] -> prints a fresh private report folder.
new_report_dir() {
    parent=${2:-${TMPDIR:-/tmp}}
    mkdir -p "$parent"
    dir=$(mktemp -d "${parent%/}/$1.XXXXXXXX") || return 1
    chmod 700 "$dir"
    printf '%s\n' "$dir"
}

# ── Helpers shared by the 1.1 cleanup and health tools ─────────────────────

SUPPORT_HOME="$HOME/Library/Application Support/Optimus/macos-support"

# kib_of PATH -> size in KiB (0 when missing or unreadable). Never follows links.
kib_of() {
    if [ -e "$1" ] && [ ! -L "$1" ]; then
        du -skx -- "$1" 2>/dev/null | awk '{s += $1} END {printf "%d", s}'
    else
        printf '0'
    fi
}

# human KIB -> "12.3 GB" style text (decimal units, like Finder).
human() {
    awk -v k="${1:-0}" 'BEGIN {
        b = k * 1024
        if (b >= 1e12) printf "%.1f TB", b / 1e12
        else if (b >= 1e9) printf "%.1f GB", b / 1e9
        else if (b >= 1e6) printf "%.1f MB", b / 1e6
        else if (b >= 1e3) printf "%.0f KB", b / 1e3
        else printf "%d B", b }'
}

# inside_home PATH -> success only for a real (non-link) path strictly inside
# the user's home folder. Every destructive helper checks this first.
inside_home() {
    case "$1" in
        "$HOME"/?*) ;;
        *) return 1 ;;
    esac
    case "$1" in *'/../'*|*'/..'|*'/./'*) return 1 ;; esac
    [ ! -L "$1" ]
}

# app_running NAME... -> success when any process with that exact name runs.
app_running() {
    for name in "$@"; do
        [ -n "$name" ] || continue
        if pgrep -xq -- "$name" 2>/dev/null; then
            return 0
        fi
    done
    return 1
}

# json_escape TEXT -> TEXT escaped for a JSON string body.
json_escape() {
    printf '%s' "$1" | awk 'BEGIN { ORS = "" } {
        gsub(/\\/, "\\\\"); gsub(/"/, "\\\""); gsub(/\t/, "\\t"); gsub(/\r/, "")
        if (NR > 1) printf "\\n"
        print }'
}

# notify TITLE MESSAGE -> a Notification Center banner, when one can be shown.
notify() {
    [ -x /usr/bin/osascript ] || return 0
    [ -z "${SSH_CONNECTION:-}" ] || return 0
    /usr/bin/osascript - "$1" "$2" >/dev/null 2>&1 <<'APPLESCRIPT' || true
on run argv
    display notification (item 2 of argv) with title (item 1 of argv) subtitle "macOS support package"
end run
APPLESCRIPT
}
