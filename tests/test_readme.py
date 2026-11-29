"""The README: the sections a reader needs first, and no platform named
outside "The host adapter" (which holds the token-permissions table)."""

import re

import pytest

from tests.conftest import ROOT

PLATFORMS = ("github", "gitlab", "bitbucket", "gitea", "forgejo", "codeberg",
             "sourcehut", "azure devops")

TEXT = (ROOT / "README.md").read_text()


def without_adapter_section(text):
    start = text.index("\n## The host adapter\n")
    rest = text[start + 1:]
    nxt = rest.find("\n## ")
    return text[:start] + (rest[nxt:] if nxt >= 0 else "")


@pytest.mark.parametrize("platform", PLATFORMS)
def test_no_platform_outside_the_host_adapter_section(platform):
    assert platform not in without_adapter_section(TEXT).lower()


def test_the_adapter_section_holds_the_token_permissions_table():
    section = TEXT[TEXT.index("\n## The host adapter\n"):]
    assert "### Token permissions" in section
    assert "github.com" in section


def test_the_stripped_text_still_has_the_rest():
    rest = without_adapter_section(TEXT)
    assert "## git-host check" in rest
    assert "## The formats" in rest


@pytest.mark.parametrize("heading", [
    "## What it is for",
    "## Publishing a tool's requirements",
    "## Running the check",
    "### Where to run it",
    "### It reports; it does not apply",
    "## The formats",
    "## git-host check",
    "## The host adapter",
])
def test_sections_exist(heading):
    assert re.search(rf"^{re.escape(heading)}$", TEXT, re.M)


def test_what_comes_first():
    order = ["## What it is for", "## Publishing a tool's requirements",
             "## Running the check", "## The formats", "## git-host check",
             "## The host adapter"]
    positions = [TEXT.index(f"\n{h}\n") for h in order]
    assert positions == sorted(positions)


def test_says_it_reports_and_does_not_apply():
    assert "has no `apply`" in TEXT
    assert "writes nothing to any repository and nothing to the host" in TEXT


def test_says_where_to_run_it():
    section = TEXT[TEXT.index("### Where to run it"):]
    section = section[:section.index("\n### ", 1)]
    for word in ("private", "secrets", "bypass", "roles", "token"):
        assert word in section


def test_the_adapter_section_says_a_tokenless_fact_is_read_that_way():
    section = TEXT[TEXT.index("\n## The host adapter\n"):]
    section = section[:section.index("\n### Token permissions")]
    assert ("A fact readable without a token is read that way when the "
            "token sent cannot see it.") in section
