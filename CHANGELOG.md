# Changelog

All notable changes to git-host are recorded here.

## [0.0.1] - 2026-11-28

### Added
- git-host, one Python 3 file (standard library and git only) with --version and --help, and install.sh, which copies git-host and templates/ from the checkout git-vendored makes into the install directory and writes its manifest
- This repository's test job: pytest with line coverage of git-host held at 99% per file and in total, counting subprocess runs, and bats tests of the shell scripts
- The two formats, git-host.requires.json (what a tool requires of its host) and git-host.json (an owner's policy), both format 1: loaded and validated (an invalid file is exit 2, naming the file, the statement and the problem; unknown facts and keys are errors), the fact vocabulary of format 1, and the JSON Schemas templates/requires.schema and templates/policy.schema, installed with the tool
