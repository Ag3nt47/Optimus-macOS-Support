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
