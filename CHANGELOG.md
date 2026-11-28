# Changelog

All notable changes to git-host are recorded here.

## [0.0.1] - 2026-11-28

### Added
- git-host, one Python 3 file (standard library and git only) with --version and --help, and install.sh, which copies git-host and templates/ from the checkout git-vendored makes into the install directory and writes its manifest
- This repository's test job: pytest with line coverage of git-host held at 99% per file and in total, counting subprocess runs, and bats tests of the shell scripts
