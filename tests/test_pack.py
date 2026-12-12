from __future__ import annotations

import hashlib
import re
import subprocess
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
SCRIPTS = sorted((ROOT / "scripts").glob("*.sh"))


def test_manifest_is_current_and_binds_every_file() -> None:
    check = subprocess.run([sys.executable, str(ROOT / "tools/build_manifest.py"), "--check"],
                           capture_output=True, text=True, check=False)
    assert check.returncode == 0, check.stderr
    lines = (ROOT / "pack-manifest.txt").read_text(encoding="utf-8").splitlines()
    assert lines[0].startswith("# optimus-macos-support ")
    listed = set()
    for line in lines[1:]:
        digest, size, mode, path = line.split(" ", 3)
        data = (ROOT / path).read_bytes()
        assert hashlib.sha256(data).hexdigest() == digest and len(data) == int(size)
        assert mode in ("644", "755") and ".." not in path
        listed.add(path)
    assert {f"scripts/{p.name}" for p in SCRIPTS} <= listed


@pytest.mark.parametrize("script", SCRIPTS, ids=lambda p: p.name)
def test_scripts_parse_and_never_elevate(script: Path) -> None:
    assert subprocess.run(["/bin/sh", "-n", str(script)], check=False).returncode == 0
    for line in script.read_text(encoding="utf-8").splitlines():
        code = line.split("#", 1)[0]
        if "sudo" in code:
            # Admin commands may only be shown to the user, never executed.
            assert "FLUSH=" in code or "printf" in code or "echo" in code, line


@pytest.mark.parametrize("script", [s for s in SCRIPTS if s.name != "lib.sh"], ids=lambda p: p.name)
def test_help_or_read_only_run_succeeds(script: Path) -> None:
    if sys.platform != "darwin":
        pytest.skip("macOS scripts")
    text = script.read_text(encoding="utf-8")
    args = ["--help"] if "--help" in text else []
    if not args and "OPTIMUS" in text:
        pytest.skip("drives the installed app")
    result = subprocess.run(["/bin/sh", str(script), *args], capture_output=True, text=True,
                            timeout=120, check=False)
    assert result.returncode in (0, 1), result.stderr


def _code(script: Path) -> list[str]:
    return [line.split("#", 1)[0] for line in script.read_text(encoding="utf-8").splitlines()]


def test_autorun_only_runs_scripts_in_the_pack() -> None:
    text = (ROOT / "scripts/optimus-autorun.sh").read_text(encoding="utf-8")
    block = text.split('CHECKS="', 1)[1].split('"\n', 1)[0]
    named = {line.split("|")[1] for line in block.splitlines() if "|" in line}
    named |= set(re.findall(r"\|(optimus-[a-z-]+\.sh)\|", text))
    assert named and all((ROOT / "scripts" / name).is_file() for name in named)


def test_cleanup_is_scan_first_and_stays_in_home() -> None:
    text = (ROOT / "scripts/optimus-mac-cleanup.sh").read_text(encoding="utf-8")
    assert "CLEAN=0" in text and 'if [ "$CLEAN" -eq 1 ]' in text
    for line in filter(None, text.split("TARGETS=$(cat <<EOF", 1)[1].split("\nEOF", 1)[0].splitlines()):
        ident, _label, path, age, _procs, _pattern = line.split("|")
        assert path.startswith(("$C", "$L", "$AS", "$DEV", "$HOME/")), ident
        assert age.isdigit(), ident
    # Every removal goes through purge()/inside_home() or the opt-in extras.
    for line in _code(ROOT / "scripts/optimus-mac-cleanup.sh"):
        assert "rm -" not in line, line


@pytest.mark.parametrize("script", SCRIPTS, ids=lambda p: p.name)
def test_no_destructive_command_outside_home(script: Path) -> None:
    for line in _code(script):
        for bad in ("rm -rf /", "diskutil erase", "tmutil delete", "csrutil disable", "spctl --master-disable", "kill -9"):
            assert bad not in line, line


def test_lib_inside_home_rejects_escapes(tmp_path: Path) -> None:
    lib = ROOT / "scripts/lib.sh"
    home = tmp_path / "home"
    (home / "Library").mkdir(parents=True)
    (home / "link").symlink_to(tmp_path)
    cases = {str(home / "Library"): 0, str(home): 1, str(home / "link"): 1,
             str(home / "Library/../.."): 1, "/etc": 1, str(tmp_path / "homeother"): 1}
    for path, expected in cases.items():
        result = subprocess.run(["/bin/sh", "-c", f'. "{lib}"; inside_home "$1"', "sh", path],
                                env={"HOME": str(home)}, check=False)
        assert result.returncode == expected, path
