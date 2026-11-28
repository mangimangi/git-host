# git-host

What a repository requires of the place it is hosted, and a check of it.

A tool says what it requires of its host (`git-host.requires.json`, shipped at the tool's root); an owner says what they have chosen for their repositories (`git-host.json`, kept in a private workspace); `git-host check` reads the host through one adapter per platform and reports each difference, and each fact it could not read as unknown.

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
