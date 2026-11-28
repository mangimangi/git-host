# git-host: agent context

git-host is to be a small vendored tool about the place a repository is hosted. A tool says what it requires of its host (`git-host.requires.json`, shipped at the tool's root); an owner says what they have chosen for their repositories (`git-host.json`, kept in a private workspace); `git-host check` reads the host through one adapter per platform and reports each difference, and each fact it could not read as unknown. Nothing is built yet: this repository holds only its setup. The design is in `mangimangi/git-dev`, `.pearls/docs/epics/git-dev-0b7f.md` (unit 8).

It is meant to be built like git-cicd, git-semver, git-vendored and git-deps: one Python 3 file, the standard library and the git CLI only, installed through git-vendored, with tests that hold line coverage at 99% and bats tests for shell. It is the one tool of the suite that is platform-facing by nature: the per-platform reader (the host adapter) is its only platform-specific code, one function per host fact, and its tests never touch a platform. The formats name no platform.

The check is meant to be run somewhere private: its report names missing secrets, who may bypass a rule, and roles.

## Vendored tools

git-vendored, git-semver and git-cicd are installed under `.vendored/` (first installed on 2026-11-28 by the planning session of `mangimangi/git-dev`, for plan `git-dev-0b7f`). They are updated only through this repository's `update-vendored` job, each update arriving as a pull request from `chore/install-<vendor>`.

A session never adds, changes, copies or deletes a vendor-protected file (anything under `.vendored/` that a manifest lists, and the workflows vendors install), and never runs `.vendored/install` by hand. The configs under `.vendored/configs/` may be changed. Before finishing, run `python3 .vendored/check --base origin/<pr-target>` and undo anything it reports.

The git-cicd config (`.vendored/configs/git-cicd.json`) declares `vendor-check`, `version-check`, `release` and `update-vendored`; there is no `test` job yet. After changing it, run `.vendored/pkg/git-cicd/git-cicd generate` and commit the generated workflows. A release is made by raising `VERSION` in the pull request (`"bump_on": "pull_request"` in `.vendored/configs/git-semver.json`); merging tags the merged commit.

## Planning and issues

Planning lives in `.pearls/docs/`; issues in `.pearls/issues.jsonl` (prefix `ght`); use the `prl` CLI. Plans that span the git- tools are kept in `mangimangi/git-dev`.
