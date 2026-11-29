# git-host: agent context

git-host is a small vendored tool about the place a repository is hosted. A tool says what it requires of its host (`git-host.requires.json`, shipped at the tool's root); an owner says what they have chosen for their repositories (`git-host.json`, kept in a private workspace); `git-host check` reads the host through one adapter per platform and reports each difference, and each fact it could not read as unknown. The design is in `mangimangi/git-dev`, `.pearls/docs/epics/git-dev-0b7f.md` (unit 8).

It is built like git-cicd, git-semver, git-vendored and git-deps: one Python 3 file, the standard library and the git CLI only, installed through git-vendored, with tests that hold line coverage at 99% per file and in total, and bats tests for shell. It is the one tool of the suite that is platform-facing by nature: the per-platform reader (the host adapter) is its only platform-specific code, one function per host fact, and its tests never touch a platform. The formats, the check, the report and the README outside its "The host adapter" section name no platform; tests enforce it.

The check reads only (no `apply`; nothing is written to a repository or a host) and is meant to be run somewhere private: its report names missing secrets, who may bypass a rule, and roles, and its token can read settings.

## Layout

- `git-host`: the tool, one executable Python 3 file (no `.py` extension; `requires-python` in `pyproject.toml` is its floor, 3.11). `--version` prints `VERSION` from beside the script. Its sections, in order:
  - the two formats: the fact vocabulary `FACTS`, and `load_requirements` / `load_policy`, which validate a file and raise `FormatError` (exit 2) naming file, statement and problem;
  - the adapter interface: `Unknown(reason)`, the registry `ADAPTERS` (host name -> mapping fact -> `fn(repository, scope)`), `url_host` and `adapter_for`;
  - gathering through git (`Fetched`: a depth-1 fetch of the default branch into a temporary bare repository, `GIT_HOST_TOKEN` passed only through a `GIT_ASKPASS` helper, every output scrubbed of it), comparison (`compare`: met / differs / unknown / conflict) and the report;
  - the host adapter for GitHub, between `# --- host adapter: GitHub ---` and `# --- end host adapter ---`: the only platform-specific code (host name, API address, paths, headers, the platform's setting names), GET requests only through `github_transport`, and `GITHUB_NEEDS`, which the README's token-permissions table repeats word for word;
  - the command line (`check`, `--version`, `--help`).
- `templates/requires.schema`, `templates/policy.schema`: JSON Schemas of the two formats, installed with the tool; tests check they agree with the loader.
- `install.sh`: git-vendored's install script. It copies `git-host`, `VERSION` (beside it, so the installed tool's `--version` prints the version it was installed at) and every file under `templates/` from `VENDOR_CHECKOUT` into `VENDOR_INSTALL_DIR` (default `.vendored/pkg/git-host`) and writes `VENDOR_MANIFEST` listing exactly those files. No network.
- `tests/`: the pytest suite (`conftest.py` imports `git-host` as the module `git_host`, removes every token from the environment, fails any test that opens a network connection, and makes local git repositories, which `git_urls` gives a URL on a named host through `url.<path>.insteadOf`); `tests/fixtures/github/` holds recorded-shape API answers fed to the adapter through an injected transport; `tests/bats/` holds the bats tests of `install.sh` and `ci/*.sh`.
- `ci/setup.sh`: setup of the `test` job: the Python floor from `pyproject.toml`, a venv with pytest, coverage 7.10+ and jsonschema, and bats.
- `ci/test.sh`: the `test` job's step: pytest under coverage (subprocess runs of `git-host` counted), line coverage of `git-host` and the total held at 99%, then the bats tests.
- `ci/update-vendored.sh`, `ci/remove-vendored.sh`: the steps of the `update-vendored` and `remove-vendored` jobs (`.vendored/install ... --pr` and `.vendored/remove <vendor> --pr`, the job's inputs passed as arguments, never through a shell). Only CI runs them.

## Vendored tools

git-vendored, git-semver, git-cicd and git-dev are installed under `.vendored/` (first installed on 2026-11-28 by the planning session of `mangimangi/git-dev`, for plan `git-dev-0b7f`; git-deps is installed too and is to be removed). They are updated only through this repository's `update-vendored` job, each update arriving as a pull request from `chore/install-<vendor>` (`chore/install-vendors` for several). The job is started, never scheduled: by the workspace's roll-out in `mangimangi/git-dev` (`git-cicd start update-vendored`) when a newer release exists, or by hand. An update of git-vendored, git-semver, git-cicd or git-dev merges by itself on a green verdict: their registries (`.vendored/manifests/<vendor>.registry`) say `"automerge": true`, a field the repository owns and git-vendored keeps on every install. A vendor is removed only through the `remove-vendored` job (started by hand with the vendor's name), which opens the removal pull request from `chore/remove-<vendor>`; the owner merges it.

A session never adds, changes, copies or deletes a vendor-protected file (anything under `.vendored/` that a manifest lists, and the workflows vendors install), and never runs `.vendored/install` by hand. The configs under `.vendored/configs/` may be changed. Before finishing, run `python3 .vendored/check --base origin/<pr-target>` and undo anything it reports.

The git-cicd config (`.vendored/configs/git-cicd.json`) declares `vendor-check`, `test` (on every pull request: `ci/setup.sh`, then `ci/test.sh`), `version-check`, `release`, `update-vendored` and `remove-vendored` (both started by hand only), and includes git-dev's `upgrade-check` (`.vendored/pkg/git-dev/jobs.json`), which runs on every pull request: it installs git-host at the commit under test in a scratch repository upgraded from each baseline. Run `bash ci/setup.sh` once and `bash ci/test.sh` before finishing; both must pass. After changing it, run `.vendored/pkg/git-cicd/git-cicd generate` and commit the generated workflows. A release is made by raising `VERSION` in the pull request (`"bump_on": "pull_request"` in `.vendored/configs/git-semver.json`); merging tags the merged commit. A change to a shipped file (`git-host`, `install.sh`, `templates/**`, the `files` of the git-semver config) needs a raised `VERSION` and a `CHANGELOG.md` entry.

## Planning and issues

Planning lives in `.pearls/docs/`; issues in `.pearls/issues.jsonl` (prefix `ght`); use the `prl` CLI. Plans that span the git- tools are kept in `mangimangi/git-dev`.
