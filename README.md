# git-host

What a repository requires of the place it is hosted, and a check of it.

## What it is for

A repository lives in git, but it is hosted somewhere, and the place it is hosted holds settings git does not: which branches take only reviewed change requests, which statuses must pass before a merge, whether a tag may move, which secrets CI can read, whether scheduled runs happen. Tools rely on those settings without git ever showing them.

git-host makes them stated and checked:

- **A tool states what it requires of its host**: a file `git-host.requires.json`, one statement per fact it relies on, each with a `why`.
- **An owner states a policy**: a file `git-host.json`, which repositories it covers, where in each the installed tools' requirement files are found, and the owner's own statements.
- **One adapter per platform reads the host.** `git-host check` gathers the requirement files of each covered repository through git, joins them with the policy, reads each fact from the host and reports, per repository and statement, whether it is met, where it differs, where two statements conflict, and what could not be read.

The formats, the check and its report name no platform; only the host adapter does (see [The host adapter](#the-host-adapter)).

## Publishing a tool's requirements

A tool ships `git-host.requires.json` at its root, installed with the tool (for a tool vendored with git-vendored, its `install.sh` copies the file into the install directory, e.g. `.vendored/pkg/<tool>/git-host.requires.json`). That is all: the tool does not install git-host, and a repository using the tool needs nothing else. The file is public documentation of what the tool needs of its host; its format is under [The formats](#the-formats).

## Running the check

An owner runs the check from a private workspace of their own:

1. Vendor git-host into the workspace through git-vendored (`python3 .vendored/install mangimangi/git-host`); it installs `.vendored/pkg/git-host/git-host` and the format schemas under `.vendored/pkg/git-host/templates/`.
2. Write `git-host.json` there: the repositories it covers, the paths of their tools' requirement files (`.vendored/pkg/*/git-host.requires.json` for vendored tools) and the owner's own statements.
3. Set `GIT_HOST_TOKEN` to a token that can read the covered repositories and their settings (see [Token permissions](#token-permissions)), and run

       .vendored/pkg/git-host/git-host check

   by hand, or as a CI job of the workspace (one step, `.vendored/pkg/git-host/git-host check`, with the token given as the job's secret `GIT_HOST_TOKEN`). The exit code says whether anything differs (see [Exit codes](#exit-codes)); `--json` gives the report as one object.

### Where to run it

Somewhere private. The report names the secrets a repository is missing, who may bypass a branch's rules and which roles can, and the token it needs can read repository settings. Run it in a private workspace, keep its output (and any CI logs of it) private, and give the token only read permissions.

### It reports; it does not apply

git-host has no `apply`. The check only reads: it writes nothing to any repository and nothing to the host, and the adapter issues only read requests. Changing a host's settings to match is left to the owner.

## Usage

    git-host check [--file git-host.json] [--repository NAME] [--json]
    git-host --version
    git-host --help

## The formats

Two files are declared, both JSON and both carrying `"format": 1`:

- **`git-host.requires.json`**: what one tool needs of the place a repository using it is hosted. The tool ships it at its root, as public documentation; the tool does not install git-host.
- **`git-host.json`**: the policy, what an owner has chosen for their repositories, which repositories it covers and where in each the installed tools' requirement files are found. It is kept in the owner's private workspace.

Both are made of **statements**. A statement names a fact in neutral words, what the fact must be, and a `why` in one sentence. Each file is validated when it is read; an invalid file is an error (exit code 2) whose message names the file, the statement (its index and fact, e.g. `requires[1] (branch.up_to_date_before_merge)`) and what is wrong. An unknown key anywhere is an error, so a typo never passes silently. The JSON Schemas `templates/requires.schema` and `templates/policy.schema` (installed with git-host) describe the same rules; git-host validates with its own code, and one rule no schema can express, that a policy statement's `repositories` are keys of the top-level `repositories`, is checked by git-host only.

### git-host.requires.json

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

| Key | Value |
|---|---|
| `format` | `1` |
| `tool` | the tool's name, a non-empty string |
| `requires` | a list of statements |

### git-host.json

```json
{
  "format": 1,
  "repositories": {
    "git-semver": {"url": "https://example.org/someone/git-semver"}
  },
  "requirements": [".vendored/pkg/*/git-host.requires.json"],
  "policy": [
    {"fact": "merge.methods", "is": ["squash"], "why": "one commit per pull request on main"},
    {"fact": "branch.required_approvals", "pattern": "main", "is": 0,
     "repositories": ["git-semver"], "why": "the owner merges; there is no second reviewer"}
  ]
}
```

| Key | Value |
|---|---|
| `format` | `1` |
| `repositories` | an object: name → `{"url": "..."}`; the URL is any URL git can fetch, a local path and a `file://` URL included |
| `requirements` | a list of path globs relative to a repository's root, where its installed tools' requirement files are found; `*` matches within one path segment |
| `policy` | a list of statements, the owner's own |

### Statements

| Key | Value |
|---|---|
| `fact` | a fact of the vocabulary below |
| `why` | required: one sentence, a non-empty string |
| `pattern` | branch and tag facts only, and required for them: a glob on the branch or tag name |
| `name` | `secret.present` only, required: the secret's name |
| `is` | what the fact must be, in the fact's value form (every fact but `tag.protected`) |
| `exactly` | `branch.required_statuses` only: `true` means no statuses other than those listed (default `false`) |
| `create`, `move`, `delete` | `tag.protected` only, at least one: `true` or `false`, whether that is allowed; a key left out is not constrained |
| `repositories` | policy statements only: a list of names from the top-level `repositories`; the statement applies only to them (without it, to every covered repository) |

### The vocabulary of format 1

| Fact | Scope | Value |
|---|---|---|
| `repository.visibility` | repository | `"public"` or `"private"` |
| `merge.methods` | repository | the set allowed, a list of `"merge"`, `"squash"`, `"rebase"`, each at most once |
| `merge.delete_source_branch` | repository | `true` or `false` |
| `merge.auto_merge_allowed` | repository | `true` or `false` |
| `branch.change_request_required` | a branch pattern | `true` or `false` (changes arrive only by a reviewed request, not a direct push) |
| `branch.required_statuses` | a branch pattern | a list of status names; `"exactly": true` means no others |
| `branch.up_to_date_before_merge` | a branch pattern | `true` or `false` |
| `branch.required_approvals` | a branch pattern | a non-negative whole number |
| `branch.force_push` | a branch pattern | `true` or `false` (allowed) |
| `branch.deletion` | a branch pattern | `true` or `false` (allowed) |
| `branch.bypass` | a branch pattern | a list of who may bypass the rules, each `<kind>:<name>` with kind `user`, `team`, `role` or `app` (e.g. `"role:admin"`), compared as a set; `[]` means nobody |
| `tag.protected` | a tag pattern | `create`, `move`, `delete`: each `true` or `false` (allowed) |
| `secret.present` | repository, and a `name` | `true` or `false`. A secret's value is never read, stored or printed |
| `ci.may_open_change_requests` | repository | `true` or `false` (the CI runner's own token may open change requests) |
| `ci.schedules_enabled` | repository | `true` or `false` |

A repository-scoped fact must not carry `pattern`. An unknown fact makes a file invalid.

Facts are only added within one `format`: a fact, once in format 1, never changes meaning or value form and is never removed. A later git-host release may add facts to format 1 (an older git-host then rejects a file using a newer fact as an unknown fact); any change other than an addition needs a new `format` number.

## git-host check

    git-host check [--file git-host.json] [--repository NAME] [--json]

| Option | Meaning |
|---|---|
| `--file PATH` | the policy file (default: `git-host.json` in the current directory) |
| `--repository NAME` | check only this covered repository; a name the policy does not cover is a command-line error (exit 2) |
| `--json` | print one JSON object instead of the text report |

For each repository the policy covers, the check:

1. **Gathers** the requirement files through git: a shallow fetch (depth 1) of the repository's default branch into a temporary repository outside any other, removed afterwards even on error. Every file on that commit matching one of the policy's `requirements` globs is read and validated; `*` matches within one path segment, so a tool's own `git-host.requires.json` at a repository's root is gathered only when a glob names it. Each file's statements are labelled with its tool and path, e.g. `git-semver (.vendored/pkg/git-semver/git-host.requires.json)`. An invalid requirements file is an error for that repository (naming file, statement and problem; exit 2); its other files and the policy are still checked.
2. **Joins** those statements with the policy's statements that apply to the repository (a policy statement with `repositories` applies only to those listed; without it, to every covered repository).
3. **Reads** each fact the statements name from the host, through the host adapter chosen by the host in the repository's URL (`https://`, `ssh://`, `git://` or `user@host:path`), once per fact and scope. A host without an adapter, and a URL without a host (a local path, `file://`), make every fact unknown: `no host adapter for <host>` (or `<url>`).
4. **Reports** each statement:

| Outcome | Meaning |
|---|---|
| `met` | the host's fact is what the statement says |
| `differs` | it is not: the report gives what was expected, what was found, which tool's file or the policy stated it, and its `why` |
| `unknown` | the fact could not be read, and why |
| `conflict` | statements about the same fact and scope that cannot all hold; each source and its `why` are named, nothing is resolved silently, and the host is not asked |

Statements are about the same scope when they name the same fact with the identical `pattern` string (no reasoning about overlapping globs) and, for `secret.present`, the same `name`. Identical statements from several sources are compared once and every source is listed.

When a statement is met: booleans, `repository.visibility` and `branch.required_approvals` are equal (approvals is an exact number); `merge.methods` and `branch.bypass` are equal as sets; `branch.required_statuses` found holds every listed status, and with `"exactly": true` no others; for `tag.protected`, each key stated (`create`, `move`, `delete`) equals what was found.

When statements conflict: different values for any fact other than `tag.protected` and `branch.required_statuses`; for `tag.protected`, the same key with different values; for `branch.required_statuses`, a statement with `"exactly": true` whose list lacks a status another requires. Two non-exact status lists never conflict: both must hold.

A repository that cannot be fetched has every statement that applies to it (the policy's) unknown, with git's error as the reason, and a note that its requirement files could not be gathered; its host is not asked.

### Exit codes

| Code | Meaning |
|---|---|
| 0 | everything met |
| 1 | a difference or a conflict (also when some facts are unknown) |
| 2 | a file or the command line is wrong |
| 3 | facts were unknown and nothing else was found |

### --json

One object, `"format": 1`; within one format, keys are only added:

```
{"format": 1,
 "repositories": [
   {"name": "...", "url": "...",
    "results": [
      {"fact": "...", "scope": "<pattern, secret name or null>",
       "outcome": "met | differs | unknown | conflict",
       "expected": ..., "found": ...,
       "sources": [{"source": "...", "why": "..."}],
       "reason": "<why unknown, or null>"}],
    "notes": ["..."], "errors": ["..."]}],
 "exit": 0}
```

`expected` is the statement's value (for `branch.required_statuses`, `{"is": [...], "exactly": ...}`); `found` is the host's value in the same neutral form, or `null` when unknown or in conflict. A conflict's `expected` lists each distinct value and each of its `sources` carries its own `expected`. When the policy file or the command line is wrong, the object is `{"format": 1, "repositories": [], "error": "...", "exit": 2}`.

### GIT_HOST_TOKEN

When set, `GIT_HOST_TOKEN` is used to read private repositories through git and to read the host. It never appears in a command line, a log line, an error message or the report: git receives it from a small `GIT_ASKPASS` helper written to the check's temporary directory, which answers a username prompt with `git-host` and a password prompt with the token from its environment (the token is never written to the file), with `GIT_TERMINAL_PROMPT=0`; any text git-host prints has the token's value replaced with `***`.

### Safety

The check reads only. It writes nothing to any repository and nothing to the host, only its temporary directories, which it removes. For `secret.present` it reports a name as present or absent and nothing more.

## The host adapter

The host is read through one adapter per platform, chosen by the host in a repository's URL. This release has one, for **GitHub** (`github.com`). It is the only platform-specific code in git-host, one clearly marked section of the script.

- It has one function per fact of the vocabulary. Each fetches its fact for a repository (and a pattern or secret name) and hands it over in the vocabulary's neutral form, or says it is unknown and why. It decides nothing: comparing is the check's.
- It reads only: it issues HTTP `GET` requests to the GitHub REST API (`api.github.com`), with the standard library, and nothing else. It is authenticated with `GIT_HOST_TOKEN` when that is set (sent as an `Authorization` header, never printed).
- A fact readable without a token is read that way when the token sent cannot see it. GitHub shows a public repository's merge settings (`merge.methods`, `merge.delete_source_branch`, `merge.auto_merge_allowed`) to anyone, but leaves them out of its answer to a token without Administration: read; when the token's answer lacks the setting, the repository is read once more without the token (no `Authorization` header) and that value is reported. Only when neither answer carries it, as for a private repository, which cannot be read without a token, is the fact unknown, naming the permission the token needs. `repository.visibility` and `tag.protected` need only Metadata: read, which every token has, so no token sees less of them than none.
- An answer saying the token may not read something (HTTP 401, 403, or 404 on a settings endpoint) makes the fact unknown, naming the permission the token needs (the table below); so do other HTTP errors, network errors and answers missing the setting. Never met, never a crash.
- Branch and tag facts are answered from every rule GitHub holds for the pattern, whichever mechanism holds it: classic branch protection and repository rulesets (branch and tag rulesets, the organization's included). A ruleset applies when its ref conditions include the pattern verbatim (`refs/heads/<pattern>`, `refs/tags/<pattern>`), `~ALL`, or `~DEFAULT_BRANCH` for the default branch, or when the pattern is a plain name its globs match, and do not exclude it the same way; only rulesets enforced as active count. Classic protection is read for every protected branch the pattern names or matches. When several rules apply, the effective (strictest) value is reported: a change request is required if any rule requires one, required statuses are the union, required approvals the maximum, up-to-date-before-merge if any rule asks it, force push and deletion are allowed only if no rule forbids them, bypass is the union of who may bypass. When no rule applies (and the rules could be read) the host's defaults are reported: no change request required, no statuses, approvals 0, not up to date, force push and deletion allowed, nobody bypasses, tags may be created, moved and deleted. GitHub's retired tag-protection feature is not read.
- `branch.bypass`: classic protection without "include administrators" gives `role:admin`; its pull-request bypass allowances give `user:<login>`, `team:<slug>` and `app:<slug>`. A ruleset's bypass actors give `role:admin`, `role:maintain`, `role:write` (repository roles), `role:organization-admin`, `team:<id>`, `app:<id>` (an installed app) and `app:deploy-key`.
- `tag.protected`: a tag ruleset's `creation` rule forbids create, its `update` or `non_fast_forward` rule forbids move, its `deletion` rule forbids delete.
- `secret.present`: the repository's Actions secrets and the organization's secrets shared with the repository both count; names only, a value is never read. The name is absent when neither lists it.
- `ci.may_open_change_requests`: the repository's workflow permission "Allow GitHub Actions to create and approve pull requests" (`can_approve_pull_request_reviews`).
- `ci.schedules_enabled`: true when Actions is enabled for the repository and none of its workflows is disabled for inactivity (`disabled_inactivity`, the state GitHub puts a scheduled workflow in after a period without activity).
- `repository.visibility`: GitHub's `internal` visibility (inside an enterprise only) is reported as `private`.

### Token permissions

What `GIT_HOST_TOKEN` needs to read each fact, as fine-grained token repository permissions (a classic token needs `repo`, and an admin of the repository for the settings marked Administration):

| Fact | What is read | Permission the token needs |
|---|---|---|
| `repository.visibility` | the repository | Metadata: read |
| `merge.methods` | the repository's merge settings | Administration: read |
| `merge.delete_source_branch` | the repository's settings | Administration: read |
| `merge.auto_merge_allowed` | the repository's settings | Administration: read |
| `branch.change_request_required` | branch protection and rulesets | Administration: read |
| `branch.required_statuses` | branch protection and rulesets | Administration: read |
| `branch.up_to_date_before_merge` | branch protection and rulesets | Administration: read |
| `branch.required_approvals` | branch protection and rulesets | Administration: read |
| `branch.force_push` | branch protection and rulesets | Administration: read |
| `branch.deletion` | branch protection and rulesets | Administration: read |
| `branch.bypass` | branch protection and rulesets' bypass actors | Administration: read |
| `tag.protected` | tag rulesets | Metadata: read |
| `secret.present` | secret names of the repository and those its organization shares | Secrets: read |
| `ci.may_open_change_requests` | the workflow permissions | Administration: read |
| `ci.schedules_enabled` | the Actions settings and the workflows' states | Administration: read and Actions: read |

### Another platform

Providing another platform takes one adapter with the same functions, one per fact, each returning the neutral form or unknown, registered for its host name in the same way (`ADAPTERS["<host>"] = ...`), in a section of its own. Nothing else changes: the formats, the check and the report name no platform.

## This repository

git-host is developed with the tools it is vendored alongside, installed under `.vendored/`. Every pull request runs the vendor check, the tests (line coverage held at 99%) and the upgrade check, which installs git-host at the commit under test in a scratch repository upgraded from each baseline and runs it there.

- **Updates** of the vendored tools come as pull requests from `chore/install-<vendor>`, opened by the `update-vendored` job. The job is started, not scheduled: by the workspace's roll-out when a newer release of an installed tool exists, or by hand (vendor, version and private flag are its inputs). An update of a tool the owner owns (git-vendored, git-semver, git-cicd, git-dev) merges by itself once its checks are green; its registry says `"automerge": true`.
- **Removing** a vendored tool is the `remove-vendored` job, started by hand with the vendor's name: it opens the removal pull request from `chore/remove-<vendor>`, which the owner merges.
