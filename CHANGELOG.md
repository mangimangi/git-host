# Changelog

All notable changes to git-host are recorded here.

## [0.1.2] - 2026-11-29

### Changed
- ght-269f: owner's tools merge on green, remove-vendored job, update-vendored started not scheduled, upgrade check, installed --version (#15)
- chore: install git-dev v0.2.0, git-vendored v0.3.1 (#14)
- chore: install git-cicd v0.5.0, git-semver v0.5.1, git-vendored v0.3.0 (#13)

## [0.1.1] - 2026-11-29

### Changed
- ght-b2cd: a fact readable without a token is not unknown under a weaker token (#11)
- chore: install git-dev v0.1.1 (#10)
- chore: install git-vendored v0.2.3 (#9)
- chore: install git-vendored v0.2.2 (#8)
- chore: install git-dev v0.1.0 (#7)
- chore: install git-semver v0.5.0, git-vendored v0.2.1 (#6)
- chore: install git-deps v0.2.0 (#5)
- chore: install git-cicd v0.4.2, git-semver v0.3.0, git-vendored v0.1.0 (#4)

## [Unreleased]

### Fixed
- An installed git-host's --version prints the version it was installed at, not "unknown": install.sh installs VERSION beside git-host (and the manifest lists it), where --version reads it
- A fact readable without a token is no longer unknown when the token sent may see less: merge.methods, merge.delete_source_branch and merge.auto_merge_allowed, which the host leaves out of its answer to a token without the permission they need, are read once more without the token (GET, no token sent) and reported as with no token at all. Only when neither read shows them (a private repository) are they unknown, naming the permission

## [0.1.0] - 2026-11-28

The first release: what a repository requires of the place it is hosted, stated by its tools and its owner, and a check of it that only reads.

### Added
- Two file formats, both "format": 1 and naming no platform: git-host.requires.json, which a tool ships at its root to say what it needs of its host, and git-host.json, an owner's policy saying which repositories it covers, where their tools' requirement files are and what the owner requires. A statement names a fact, what it must be and why; the vocabulary has fifteen facts (visibility, merge methods and settings, branch rules, tag protection, secrets present, CI settings). Both files are validated strictly (an invalid file exits 2, naming the file, the statement and the problem), and JSON Schemas for both are installed under templates/
- git-host check: for each covered repository it reads the requirement files through git (a shallow fetch into a temporary directory, removed afterwards), joins them with the policy, reads each fact from the host and reports each statement as met, differing (expected, found, who stated it and why), conflicting (two statements that cannot both hold) or unknown (and why). Text or --json; exit codes 0 met, 1 a difference or conflict, 2 a file or the command line is wrong, 3 only unknowns. It reads only: nothing is written to any repository or to the host. GIT_HOST_TOKEN reads private repositories and the host and never appears in output
- The host adapter for GitHub: one function per fact, reading the platform's API with read requests only, from classic branch protection and rulesets alike; a fact the token may not read is unknown, naming the permission it needs. A host without an adapter makes every fact unknown
- git-host itself: one Python 3 file (standard library and git only), install.sh for git-vendored, and the repository's test job holding line coverage at 99%
