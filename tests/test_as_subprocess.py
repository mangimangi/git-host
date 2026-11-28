"""git-host started as a real process, the way CI and users run it.

These run the script through its `#!` line as a subprocess, so they cover the
`if __name__ == "__main__"` entry point and show that coverage counts a
script a test starts as a subprocess (`patch = ["subprocess"]` in
pyproject.toml).
"""

import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).parent.parent
GIT_HOST = str(ROOT / "git-host")


def _env(**extra):
    """The test's environment with this interpreter first on PATH.

    The `#!/usr/bin/env python3` line then finds the interpreter running the
    tests (the CI venv's, which has coverage), not whatever python3 the
    machine has.
    """
    bindir = str(Path(sys.executable).parent)
    return dict(os.environ, **extra,
                PATH=bindir + os.pathsep + os.environ.get("PATH", ""))


def run(cwd, *args, **env):
    return subprocess.run([GIT_HOST, *args], cwd=cwd, env=_env(**env),
                          capture_output=True, text=True, check=False)


class TestGitHostProcess:
    def test_version_prints_the_checkouts_version(self, tmp_path):
        result = run(tmp_path, "--version")
        assert result.returncode == 0, result.stderr
        assert result.stdout.strip() == (ROOT / "VERSION").read_text().strip()

    def test_help_exits_0(self, tmp_path):
        result = run(tmp_path, "--help")
        assert result.returncode == 0
        assert result.stdout.startswith("usage: git-host")

    def test_no_command_prints_usage_and_exits_2(self, tmp_path):
        result = run(tmp_path)
        assert result.returncode == 2
        assert "usage: git-host" in result.stderr

    def test_bad_option_exits_2(self, tmp_path):
        result = run(tmp_path, "--frobnicate")
        assert result.returncode == 2
