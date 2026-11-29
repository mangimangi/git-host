"""This repository's vendor registries: the owner's tools merge on green.

Read the way the installed git-vendored reads them (`.vendored/install`'s
own `load_config`, from the repository root), not by parsing the files here:
what counts is the value git-vendored acts on when it opens an update."""

import importlib.machinery
import importlib.util
import json

import pytest

from tests.conftest import ROOT

# The vendors the owner owns that this repository has installed, and whose
# updates merge on a green verdict.
OWNER_TOOLS = ("git-vendored", "git-semver", "git-cicd", "git-dev")


@pytest.fixture(scope="module")
def install():
    """The installed .vendored/install, imported as a module."""
    path = str(ROOT / ".vendored" / "install")
    loader = importlib.machinery.SourceFileLoader("vendored_install", path)
    spec = importlib.util.spec_from_loader("vendored_install", loader,
                                           origin=path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


@pytest.fixture
def vendors(install, monkeypatch):
    """The vendors as .vendored/install loads them from this repository."""
    monkeypatch.chdir(ROOT)
    return install.load_config()["vendors"]


@pytest.mark.parametrize("vendor", OWNER_TOOLS)
def test_the_installed_install_reads_automerge_true(vendors, vendor):
    assert vendors[vendor].get("automerge") is True


@pytest.mark.parametrize("vendor", OWNER_TOOLS)
def test_an_update_of_each_requests_auto_merge(install, vendors, vendor):
    requested, line = install._automerge_decision(
        [{"vendor": vendor, "changed": True}], vendors)
    assert requested is True, line


def test_an_update_of_all_of_them_requests_auto_merge(install, vendors):
    changed = [{"vendor": v, "changed": True} for v in OWNER_TOOLS]
    requested, line = install._automerge_decision(changed, vendors)
    assert requested is True, line


def test_git_deps_is_left_alone(vendors):
    if "git-deps" in vendors:
        assert "automerge" not in vendors["git-deps"]


@pytest.mark.parametrize("vendor", OWNER_TOOLS)
def test_automerge_is_in_the_registry_file(vendor):
    registry = json.loads(
        (ROOT / ".vendored" / "manifests" / f"{vendor}.registry").read_text())
    assert registry["automerge"] is True
