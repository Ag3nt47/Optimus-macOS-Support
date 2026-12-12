#!/usr/bin/env python3
"""Regenerate ``pack-manifest.txt`` (maintainers only).

    python3 tools/build_manifest.py            # rewrite
    python3 tools/build_manifest.py --check    # fail when stale

The manifest is plain text so Optimus's downloader can verify it with nothing
but /bin/sh, curl and shasum, on any macOS:

    # optimus-macos-support <version>
    <sha256> <size> <mode> <path>

Optimus pins the SHA-256 and size of this one file, which binds every byte of
the package.
"""
from __future__ import annotations

import argparse
import hashlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
VERSION = "1.1.0"
INSTALL_DIRS = ("scripts", "docs")
INSTALL_FILES = ("README.md", "LICENSE")
SAFE_PATH = re.compile(r"(?:(?:scripts|docs)/[A-Za-z0-9][A-Za-z0-9._-]{0,120}|README\.md|LICENSE)")


def render() -> str:
    paths = [ROOT / name for name in INSTALL_FILES]
    for directory in INSTALL_DIRS:
        paths += sorted(p for p in (ROOT / directory).iterdir() if p.is_file())
    lines = [f"# optimus-macos-support {VERSION}"]
    for path in sorted(paths, key=lambda p: p.relative_to(ROOT).as_posix()):
        relative = path.relative_to(ROOT).as_posix()
        if not SAFE_PATH.fullmatch(relative) or path.is_symlink():
            raise SystemExit(f"unsafe or unsupported path: {relative}")
        data = path.read_bytes()
        mode = "755" if relative.endswith(".sh") and relative != "scripts/lib.sh" else "644"
        lines.append(f"{hashlib.sha256(data).hexdigest()} {len(data)} {mode} {relative}")
    return "\n".join(lines) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    target = ROOT / "pack-manifest.txt"
    content = render()
    current = target.read_text(encoding="utf-8") if target.is_file() else None
    if current != content:
        if args.check:
            print("pack-manifest.txt is stale", file=sys.stderr)
            return 1
        with open(target, "w", encoding="utf-8", newline="\n") as stream:
            stream.write(content)
    raw = target.read_bytes()
    print(f"pack-manifest.txt sha256={hashlib.sha256(raw).hexdigest()} size={len(raw)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
