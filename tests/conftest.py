"""Shared fixtures for git-host tests."""

import importlib.machinery
import importlib.util
import socket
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
