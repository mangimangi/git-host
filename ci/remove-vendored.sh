#!/bin/bash
# ci/remove-vendored.sh - the step of git-host's own `remove-vendored` job:
# remove a vendored tool by opening its removal pull request (from
# chore/remove-<vendor>, where .vendored/check accepts a complete removal).
# The repository's owner merges it: .vendored/remove never requests
# auto-merge for a removal.
#
# Only CI runs this script (started by hand from the Manual workflow); a
# session never runs it or .vendored/remove itself. The vendor is the job's
# one declared input, required, passed to .vendored/remove as one argument,
# never through a shell; an empty value is refused. .vendored/remove reads
# CICD_WRITE_TOKEN (the job declares it) itself to push the branch; GH_TOKEN
# is that token, else the workflow's own GITHUB_TOKEN, as for
# ci/update-vendored.sh. No token is ever printed.
set -euo pipefail

VENDOR="${CICD_INPUT_VENDOR:-}"
if [ -z "$VENDOR" ]; then
    echo "ci/remove-vendored.sh: no vendor given; the vendor input names the vendor to remove" >&2
    exit 2
fi

export GH_TOKEN="${CICD_WRITE_TOKEN:-${GITHUB_TOKEN:-}}"
ARGS=("$VENDOR" --pr)
exec python3 .vendored/remove "${ARGS[@]}"
