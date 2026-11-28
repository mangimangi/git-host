"""git-host started as a real process, the way CI and users run it.

These run the script through its `#!` line as a subprocess, so they cover the
`if __name__ == "__main__"` entry point and show that coverage counts a
script a test starts as a subprocess (`patch = ["subprocess"]` in
pyproject.toml).
"""

import json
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

    def test_check_from_a_workspace(self, tmp_path, make_source):
        src = make_source("repo-a")
        src.write(".vendored/pkg/tool-a/git-host.requires.json", {
            "format": 1, "tool": "tool-a", "requires": [
                {"fact": "ci.schedules_enabled", "is": True,
                 "why": "the tool runs on a schedule"}]}).commit()
        ws = tmp_path / "ws"
        ws.mkdir()
        (ws / "git-host.json").write_text(json.dumps({
            "format": 1, "repositories": {"repo-a": {"url": src.url}},
            "requirements": [".vendored/pkg/*/git-host.requires.json"],
            "policy": []}))
        result = run(ws, "check", "--json", GIT_HOST_TOKEN="tok_SECRET_x")
        assert result.returncode == 3, result.stderr
        data = json.loads(result.stdout)
        [r] = data["repositories"][0]["results"]
        assert r["outcome"] == "unknown"
        assert r["reason"] == f"no host adapter for {src.url}"
        assert "tok_SECRET_x" not in result.stdout + result.stderr
