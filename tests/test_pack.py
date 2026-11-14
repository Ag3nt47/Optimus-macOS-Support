from __future__ import annotations

import hashlib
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
