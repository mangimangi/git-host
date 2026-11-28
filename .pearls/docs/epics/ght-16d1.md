# git-host: requirements, policy, the host adapter, and `check`

Unit 8 of plan `git-dev-0b7f` (record: `mangimangi/git-dev`, `.pearls/docs/epics/git-dev-0b7f.md`). This repository holds only its setup (git-vendored 0.1.0, git-semver 0.3.0, git-cicd 0.4.0; jobs `vendor-check`, `version-check`, `release`, `update-vendored`; `VERSION` 0.0.0). Reference repository to build like: `mangimangi/git-deps` (one Python file, `install.sh`, `ci/setup.sh`, `ci/test.sh`, `pyproject.toml`, `tests/`).

## Problem

The git- tools need things of the place a repository is hosted that git itself cannot state: version tags that cannot be moved, a verdict that is required before a merge, branches up to date before merging, a token that can open pull requests. Today these are prose in each README, and each repository is set by hand and drifts with nothing to say so (`mangimangi/git-dev`, `.pearls/docs/ideas/check-a-repository-against-a-profile-of-settings.md`: a weekly update disabled for five months, a green pull request blocked by a stale required check, merges past a red verdict that nothing required).

Decided with the owner on 2026-11-28:

- Two different things are declared. **What a tool needs of its host**: the tool ships a file, `git-host.requires.json`; it is public documentation already. **What an owner has chosen** for their repositories (squash only, no required review, who may bypass): a policy file, `git-host.json`, kept with the owner's private workspace.
- The check runs from the workspace against its repositories, not as a job inside each one. Settings do not change with a pull request; the report is the sensitive part (missing secrets, who may bypass, roles); the check needs a token that should not sit in every repository's CI.
- A tool that publishes requirements does not install git-host. Only whoever runs the check does.
- git-host is the one tool of the suite that is platform-facing by nature. The per-platform reader is the **host adapter**: one function per host fact, it fetches a fact and hands it over and decides nothing. Everything else (the formats, gathering requirements, comparing, reporting) names no platform.
- First slice: read and report. No `apply`.

Proposed by the planning session and not yet confirmed by the owner (build to them; they are stated here so they can be corrected in one place): the fact vocabulary below; that the policy names the paths where installed tools' requirement files are found; the token variable `GIT_HOST_TOKEN`; the exit codes.

## What ships

- **The repository becomes a tool: skeleton, tests job, installer**
  - vehicle: issue (ght-16d1.1)
  - target repo: git-host
  - affected surface: `git-host` (new, one Python 3 file, standard library and the git CLI only), `pyproject.toml` (`requires-python = ">=3.11"`), `ci/setup.sh`, `ci/test.sh`, `tests/`, `install.sh`, `.vendored/configs/git-cicd.json`, `.vendored/configs/git-semver.json`, `.github/workflows/` (regenerated only by `git-cicd generate`), `AGENTS.md`
  - shape: `git-host --version` and `git-host --help` work. A `test` job on `open` for every branch runs the suite with line coverage enforced at 99% per file and in total (measured by file name, counting runs the tests start as subprocesses), and bats tests for shell scripts, set up as in `mangimangi/git-deps` (`ci/setup.sh` installs the floor `requires-python` names; no Python version is written in a workflow). `install.sh` installs the tool into `.vendored/pkg/git-host/` when run by git-vendored (`VENDOR_CHECKOUT`, `VENDOR_INSTALL_DIR`, `VENDOR_MANIFEST`), copying from the checkout through no platform API. `.vendored/configs/git-semver.json` lists the tool's files so a change to them requires a version bump.
  - acceptance criteria: the `test` job exists in the config and the generated workflows match (`git-cicd verify`); coverage is enforced at 99%; `install.sh` run with `VENDOR_CHECKOUT` set to a local checkout installs the tool and writes a manifest listing exactly the files it installed, proven by a test in a scratch repository; no vendor-protected file is edited by hand; `AGENTS.md` no longer says nothing is built.

- **The two formats: `git-host.requires.json` and `git-host.json`**
  - vehicle: issue (ght-16d1.2)
  - target repo: git-host
  - affected surface: `git-host` (loading and validating both files), `templates/requires.schema`, `templates/policy.schema`, `README.md`, `tests/`
  - shape: both files carry `"format": 1`.

    A requirements file states what one tool needs of a host, as a list of statements. Each statement names a **fact** in neutral words, what the fact must be, and a `why` in one sentence:

    ```json
    {
      "format": 1,
      "tool": "git-semver",
      "requires": [
        {"fact": "tag.protected", "pattern": "v*", "move": false, "delete": false,
         "why": "a released version's tag must never point at another commit"},
        {"fact": "branch.up_to_date_before_merge", "pattern": "main", "is": true,
         "why": "two pull requests can otherwise bump to the same version"}
      ]
    }
    ```

    A policy file states what an owner has chosen, with the same statements, plus which repositories it covers and where in each the installed tools' requirement files are found:

    ```json
    {
      "format": 1,
      "repositories": {
        "git-semver": {"url": "https://github.com/mangimangi/git-semver"}
      },
      "requirements": [".vendored/pkg/*/git-host.requires.json"],
      "policy": [
        {"fact": "merge.methods", "is": ["squash"], "why": "one commit per pull request on main"},
        {"fact": "branch.required_approvals", "pattern": "main", "is": 0,
         "repositories": ["git-semver"], "why": "the owner merges; there is no second reviewer"}
      ]
    }
    ```

    The fact vocabulary of format 1 (the complete list; an unknown fact is an invalid file):

    | Fact | Scope | Value |
    |---|---|---|
    | `repository.visibility` | repository | `public` or `private` |
    | `merge.methods` | repository | the set allowed, of `merge`, `squash`, `rebase` |
    | `merge.delete_source_branch` | repository | true or false |
    | `merge.auto_merge_allowed` | repository | true or false |
    | `branch.change_request_required` | a branch `pattern` | true or false (changes arrive only by a reviewed request, not a direct push) |
    | `branch.required_statuses` | a branch `pattern` | a list of status names; `"exactly": true` means no others |
    | `branch.up_to_date_before_merge` | a branch `pattern` | true or false |
    | `branch.required_approvals` | a branch `pattern` | a number |
    | `branch.force_push` | a branch `pattern` | true or false (allowed) |
    | `branch.deletion` | a branch `pattern` | true or false (allowed) |
    | `branch.bypass` | a branch `pattern` | a list of who may bypass the rules; `[]` means nobody |
    | `tag.protected` | a tag `pattern` | `create`, `move`, `delete`: each true or false (allowed) |
    | `secret.present` | repository | a `name`; true or false. A value is never read, stored or printed |
    | `ci.may_open_change_requests` | repository | true or false (the runner's own token may open them) |
    | `ci.schedules_enabled` | repository | true or false |
  - acceptance criteria: each file is validated on load and an invalid one is an error (exit 2) that names the file, the statement and what is wrong: a missing or unsupported `format`, an unknown fact, a missing `pattern` where the fact is scoped by one, a value of the wrong type, a statement with no `why`; the two schemas are shipped under `templates/` and agree with the validation (a test checks every example in the README against both); a repository URL is any URL git can fetch; no fact name, key or documented value names a platform; the README documents both formats and the full vocabulary and says that facts are only added within one `format`.

- **`git-host check`: gather, compare, report**
  - vehicle: issue (ght-16d1.3)
  - target repo: git-host
  - affected surface: `git-host` (`cmd_check`, gathering, comparison, report), `README.md`, `tests/`
  - shape: `git-host check [--file git-host.json] [--repository <name>] [--json]`. For each covered repository it (1) reads, **through git** (a shallow fetch of the repository's default branch into a temporary directory outside any repository, removed afterwards), every file matching the policy's `requirements` paths; (2) joins those statements with the policy's statements that apply to the repository; (3) asks the host adapter for each fact the statements name; (4) reports, per repository and per statement: **met**, **differs** (what was expected, what was found, which tool's file or the policy stated it, and its `why`), or **unknown** (the fact could not be read, and why). Two statements about the same fact and scope that cannot both hold are reported as a **conflict** naming both sources; they are not resolved silently.

    Exit codes, as in git-deps: 0 everything met; 1 a difference or a conflict (also when some facts are unknown); 2 a file or the command line is wrong; 3 facts were unknown and nothing else was found. `--json` prints one object carrying `"format"`. The check writes nothing to any repository and nothing to the host.

    Reading a repository through git uses `GIT_HOST_TOKEN` when it is set (for a private repository), passed to git without ever appearing in a command line, a log line or an error message; a fact about a repository that cannot be fetched is unknown, never met.
  - acceptance criteria: with a fake adapter (a table of facts given to the comparison in tests), each outcome (met, differs, unknown, conflict) is produced and reported with its source and `why`; requirement files are gathered from local git repositories used as sources, at paths matching the policy's globs, and a tool's own root-level `git-host.requires.json` is not gathered unless a path names it; a policy statement limited by `repositories` applies only there; `--repository` limits the run to one; each exit code is covered; a token given in `GIT_HOST_TOKEN` appears in no output, proven by a test that fails the run on purpose; an unreachable repository yields unknown for its facts and exit 3 when nothing else was found; `secret.present` reports a name as present or absent and nothing more.

- **The host adapter for GitHub**
  - vehicle: issue (ght-16d1.4)
  - target repo: git-host
  - affected surface: `git-host` (one clearly delimited section: the adapter interface and the GitHub adapter), `README.md`, `tests/`
  - shape: the adapter interface is one function per fact of the vocabulary, each taking a repository and a scope and returning the fact's value in the vocabulary's neutral form, or "unknown" with a reason. The adapter is chosen from the repository URL's host (`github.com` selects the GitHub adapter; any other host has none, and every host fact for it is unknown with the reason "no host adapter for <host>"). The GitHub adapter reads the platform's HTTP API with the standard library only, authenticated with `GIT_HOST_TOKEN`; a response that says the token may not read something (401, 403, 404 on a settings endpoint) is unknown with that reason, never met and never a crash. All platform-specific code (endpoint paths, the platform's names for settings, header names) is inside the adapter section and nowhere else in the file.
  - acceptance criteria: every fact of the vocabulary has an adapter function and a test that feeds it recorded-shape responses through an injected transport (no test opens a network connection; the suite fails if one is attempted); branch and tag facts are answered from the platform's rules for the given pattern whichever of its mechanisms holds them; missing permission yields unknown with a reason that names what the token would need, in the README's words; a grep-style test asserts that the platform's host name and API paths occur only inside the adapter section; the README has a section "The host adapter" that lists what the adapter does, what a token needs to read each fact, and what providing another platform would take (one adapter with the same functions).

- **Documentation and first release**
  - vehicle: issue (ght-16d1.5)
  - target repo: git-host
  - affected surface: `README.md`, `AGENTS.md`, `CHANGELOG.md`, `VERSION`
  - shape: the README says what git-host is for in git's terms (a tool states what it requires of its host; an owner states a policy; one adapter per platform reads the host), how a tool publishes requirements (a file at its root, installed with the tool; no need to install git-host), how an owner runs the check (vendor git-host into a private workspace, write `git-host.json`, run `check` as a job or by hand), and **where to run it**: somewhere private, because the report names missing secrets, who may bypass rules and roles, and the token it needs can read settings; it says plainly that it reports and does not apply. The version is raised to 0.1.0 in the pull request.
  - acceptance criteria: the sections exist; the README names no platform outside "The host adapter" section and the token-permissions table; the changelog entry describes 0.1.0 in plain words; `VERSION` is 0.1.0.

## Acceptance criteria

- From a private workspace holding `git-host.json`, one command reports, for each covered repository, where its host differs from what its installed tools require and what the policy says, and what could not be read.
- A tool can publish its requirements with a single JSON file and no dependency on git-host.
- All platform-specific code is in one named adapter; the formats, the comparison and the report name no platform; the tests never touch a platform.
- Nothing is written to a repository or to the host; no secret value or token is ever printed.
- Line coverage is at 99% or more per file and in total; the verdict passes; `VERSION` is 0.1.0.

## Out of scope

- `git-host apply`, or any write to the host.
- Shipping `git-host.requires.json` in git-semver, git-cicd and git-vendored, and the policy file and first run in git-dev (later units of the plan).
- Conditional requirements (a statement that applies only under some configuration of the tool).
- Host acts (opening a pull request, creating a release, posting a status) moving behind git-host: an idea in git-dev, not this unit. The adapter is built one function per fact so that acts have somewhere to land later.
- A second platform's adapter.
- Running the check as a job inside each public repository.

## Issues

Order: ght-16d1.1 → ght-16d1.2 → ght-16d1.3 → ght-16d1.4 → ght-16d1.5 (each blocked by the one before; ght-16d1.5 also by ght-16d1.3).

- ght-16d1.1 — skeleton, `test` job with 99% coverage, `install.sh`, `git-semver.json` files, `AGENTS.md`.
- ght-16d1.2 — the two formats, their loaders and validation (exit 2), `templates/*.schema`, README formats and vocabulary.
- ght-16d1.3 — `git-host check`: gathering through git, comparison, conflicts, report, exit codes, `--json`, `GIT_HOST_TOKEN` handling, and the platform-neutral adapter interface and host registry (no adapter registered).
- ght-16d1.4 — the GitHub adapter in one delimited section, registered for `github.com`; README "The host adapter" and token-permissions table.
- ght-16d1.5 — README overview and where to run it, `AGENTS.md`, `CHANGELOG.md`, `VERSION` 0.1.0.

## Refinement decisions

- The planning doc has no `repo:` frontmatter; every section targets git-host, so all five sections became issues here, one per section (ght-16d1.1–.5). Reason: each section is already sized as one pull request with its own acceptance criteria.
- The adapter interface (one function per fact, `Unknown(reason)`, host→adapter registry, `no host adapter for <host>`) is built in ght-16d1.3, not ght-16d1.4; ght-16d1.4 implements it and registers `github.com`. Reason: `check` cannot be built or tested with a fake adapter without the interface, and it keeps platform names out of ght-16d1.3.
- For a URL with no host (local path, `file://`), the unknown reason is `no host adapter for <url>` (ght-16d1.3). Reason: tests use local repositories as sources and the reason must still name something.
- If version-check demands a bump in ght-16d1.1 because `git-semver.json` `files` now matches the new files, `VERSION` goes to 0.0.1; 0.1.0 is kept for ght-16d1.5 (ght-16d1.1). Reason: the doc makes 0.1.0 the first release.
- `install.sh` installs `git-host` and every file under `templates/` (ght-16d1.1; ght-16d1.2 extends its test to the schemas). Reason: the schemas ship under `templates/` and the manifest must list exactly what is installed.
- Statement keys: every fact carries its value in `is`, except `tag.protected` (one or more of `create`/`move`/`delete`); `secret.present` carries `name` and `is`; `branch.required_statuses` takes optional `exactly`; `branch.required_approvals` is a non-negative integer (ght-16d1.2). Reason: matches both examples in the doc.
- `branch.bypass` entries are `<kind>:<name>` with kind `user`, `team`, `role` or `app`, compared as a set (ght-16d1.2). Reason: "a list of who" needs a neutral form that names people, groups, roles and automation without platform words.
- Unknown keys at top level or in a statement are invalid; `repositories` is allowed only on policy statements and must name covered repositories (ght-16d1.2). Reason: a typo must never pass silently.
- "Facts are only added within one `format`" is read as: a fact in format 1 never changes or is removed; later releases may add facts to format 1; any other change needs a new `format` (ght-16d1.2). Reason: reconciles it with "the complete list; an unknown fact is an invalid file".
- The tool validates with its own standard-library code; the schemas are checked for agreement in tests only (ght-16d1.2). Reason: standard library only.
- Same scope means the same fact, an identical `pattern` string and, for `secret.present`, the same `name`; no glob-overlap reasoning (ght-16d1.3). Reason: overlap between globs is not well defined and would merge distinct rules.
- Comparison: `branch.required_approvals` is exact; `merge.methods` and `branch.bypass` compare as sets; `branch.required_statuses` is "contains", and with `exactly` "no others"; two non-exact status lists combine rather than conflict; identical statements from several sources are compared once and list every source (ght-16d1.3). Reason: the policy example `is: 0` means no required review, and the doc's `exactly` implies containment otherwise.
- Requirement path globs: `*` matches within one path segment, as git-semver's matcher does (ght-16d1.3). Reason: `.vendored/pkg/*/git-host.requires.json` must not reach deeper files or the root file.
- `GIT_HOST_TOKEN` reaches git through a `GIT_ASKPASS` helper that prints it from the environment (username `git-host`), with `GIT_TERMINAL_PROMPT=0`, and git's stderr is scrubbed of the token (ght-16d1.3). Reason: the token never enters argv or a file, and no platform-specific header or username is used.
- A repository that cannot be fetched: its policy statements are unknown with git's (scrubbed) error and the adapter is not asked (ght-16d1.3). Reason: "a fact about a repository that cannot be fetched is unknown, never met".
- `--json` shape `{"format":1,"repositories":[{"name","url","results":[{"fact","scope","outcome","expected","found","sources","reason"}]}],"exit":n}` (ght-16d1.3). Reason: the doc requires only `"format"`; an explicit shape gives tests something to hold.
- When classic protection and rulesets both hold rules for a pattern, the adapter reports the effective (strictest) value; with readable rules and none matching, the host default is reported, not unknown (ght-16d1.4). Reason: a requirement is about what the host enforces.
- The no-network rule is enforced by a test fixture that makes any socket connect raise (ght-16d1.4). Reason: "the suite fails if one is attempted".
- The README's no-platform rule is enforced by a test (ght-16d1.5). Reason: makes the acceptance criterion checkable.
