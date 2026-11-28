# Changelog

All notable changes to git-host are recorded here.

## [0.0.1] - 2026-11-28

### Added
- git-host, one Python 3 file (standard library and git only) with --version and --help, and install.sh, which copies git-host and templates/ from the checkout git-vendored makes into the install directory and writes its manifest
- This repository's test job: pytest with line coverage of git-host held at 99% per file and in total, counting subprocess runs, and bats tests of the shell scripts
- The two formats, git-host.requires.json (what a tool requires of its host) and git-host.json (an owner's policy), both format 1: loaded and validated (an invalid file is exit 2, naming the file, the statement and the problem; unknown facts and keys are errors), the fact vocabulary of format 1, and the JSON Schemas templates/requires.schema and templates/policy.schema, installed with the tool
- git-host check [--file git-host.json] [--repository NAME] [--json]: for each repository the policy covers, gathers its installed tools' requirement files through git (a shallow fetch of the default branch into a temporary directory, removed afterwards), joins them with the policy's statements, reads each fact once through the host adapter for the URL's host, and reports each statement as met, differs (expected, found, source and why), unknown (and why) or conflict (both sources and whys). Exit codes 0, 1, 2, 3; --json prints one format-1 object. GIT_HOST_TOKEN reads private repositories through a GIT_ASKPASS helper and never appears in output. A host without an adapter makes every fact unknown
- The host adapter for GitHub (github.com), the only platform-specific code, in one marked section: one function per fact reading the REST API with GET requests only (standard library), authenticated with GIT_HOST_TOKEN; branch and tag facts from classic branch protection and rulesets (branch and tag, the organization's included), the strictest value when several rules apply and the host's defaults when none does; a refusal (401, 403, 404), another HTTP error or a network error is unknown, naming the permission the token needs (the README's token-permissions table)
