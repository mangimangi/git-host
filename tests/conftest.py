"""Shared fixtures for git-host tests."""

import importlib.machinery
import importlib.util
import json
import os
import socket
import subprocess
import sys
from pathlib import Path

import pytest

# ── Import git-host as a module ─────────────────────────────────────────────

ROOT = Path(__file__).parent.parent


def _import_extensionless(name, filename):
    """Import a script without .py extension as a Python module."""
    filepath = str(ROOT / filename)
    loader = importlib.machinery.SourceFileLoader(name, filepath)
    spec = importlib.util.spec_from_loader(name, loader, origin=filepath)
    module = importlib.util.module_from_spec(spec)
    module.__file__ = filepath
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


_import_extensionless("git_host", "git-host")


# ── Token guard ─────────────────────────────────────────────────────────────

# Tokens no test may read from the runner. A test that needs one sets a fake
# value with monkeypatch; test_token_guard.py fails without this fixture.
TOKENS = ("CICD_WRITE_TOKEN", "CICD_READ_TOKEN", "VENDOR_PAT", "GH_TOKEN",
          "GITHUB_TOKEN", "GIT_HOST_TOKEN")


@pytest.fixture(autouse=True)
def _no_real_tokens(monkeypatch):
    """Remove every token from the environment before each test."""
    for name in TOKENS:
        monkeypatch.delenv(name, raising=False)


# ── No network ──────────────────────────────────────────────────────────────

class NetworkAttempted(AssertionError):
    pass


@pytest.fixture(autouse=True)
def _no_network(monkeypatch):
    """No test opens a network connection: connecting any socket other than
    a local (AF_UNIX) one fails the test."""
    real_connect = socket.socket.connect
    real_connect_ex = socket.socket.connect_ex

    def guard(real):
        def connect(self, address):
            if self.family == getattr(socket, "AF_UNIX", None):
                return real(self, address)
            raise NetworkAttempted(f"a test tried to connect to {address!r}")
        return connect

    monkeypatch.setattr(socket.socket, "connect", guard(real_connect))
    monkeypatch.setattr(socket.socket, "connect_ex", guard(real_connect_ex))
    monkeypatch.setattr(socket, "create_connection", _refuse_connection)


def _refuse_connection(address, *args, **kwargs):
    raise NetworkAttempted(f"a test tried to connect to {address!r}")


# ── Local git repositories ──────────────────────────────────────────────────

def git(*args, cwd=None):
    """git with no host config, for making repositories in tests."""
    env = dict(os.environ, GIT_CONFIG_NOSYSTEM="1",
               GIT_CONFIG_GLOBAL=os.devnull)
    return subprocess.run(
        ["git", "-c", "user.name=Test", "-c", "user.email=test@example.invalid",
         "-c", "commit.gpgsign=false", *args],
        cwd=cwd, env=env, check=True, capture_output=True, text=True).stdout


class Source:
    """A git repository in tmp_path standing in for a covered repository.

    Its default branch is named trunk (not main), so the check is shown to
    read the default branch (HEAD) rather than a branch name.
    """

    def __init__(self, path):
        self.path = path
        self.url = str(path)
        path.mkdir(parents=True)
        git("init", "--quiet", "--initial-branch=trunk", cwd=path)

    def write(self, relpath, content):
        target = self.path / relpath
        target.parent.mkdir(parents=True, exist_ok=True)
        if not isinstance(content, str):
            content = json.dumps(content)
        target.write_text(content)
        return self

    def commit(self, message="commit"):
        git("add", "-A", cwd=self.path)
        git("commit", "--quiet", "--allow-empty", "-m", message,
            cwd=self.path)
        return self


@pytest.fixture
def make_source(tmp_path):
    count = [0]

    def make(name=None):
        count[0] += 1
        return Source(tmp_path / "sources" / (name or f"source{count[0]}"))
    return make


@pytest.fixture
def git_urls(tmp_path, monkeypatch):
    """Let a test give a local repository a URL on a named host.

    git_urls(url, source) makes git fetch `url` from the source's path
    (url.<path>.insteadOf in a global config of the test's own), so the
    check sees the URL's host and git reads a local repository: no network.
    """
    config = tmp_path / "gitconfig"
    config.write_text("")
    monkeypatch.setenv("GIT_CONFIG_GLOBAL", str(config))
    monkeypatch.setenv("GIT_CONFIG_NOSYSTEM", "1")

    def add(url, source):
        with config.open("a") as f:
            f.write(f'[url "{source.path}"]\n\tinsteadOf = {url}\n')
        return url
    return add
