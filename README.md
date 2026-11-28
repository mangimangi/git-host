# git-host

What a repository requires of the place it is hosted, and a check of it.

A tool says what it requires of its host (`git-host.requires.json`, shipped at the tool's root); an owner says what they have chosen for their repositories (`git-host.json`, kept in a private workspace); `git-host check` reads the host through one adapter per platform and reports each difference, and each fact it could not read as unknown. The formats and the check arrive in the next releases; see `AGENTS.md`.

## Usage

    git-host --version
    git-host --help

Exit codes: 0 everything met; 1 a difference or a conflict; 2 a file or the command line is wrong; 3 facts were unknown and nothing else was found.
