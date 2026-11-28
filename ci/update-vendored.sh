#!/bin/bash
# ci/update-vendored.sh - the step of git-host's own `update-vendored` job:
# install or update the vendored tools and open the install pull requests
# (one per vendor, from chore/install-<vendor>).
#
# Only CI runs this script (the Monday schedule, or a manual run from the
# Manual workflow); a session never runs it or .vendored/install itself. The
# vendor, version and private flag are the job's declared inputs (defaults
# all, latest, false), passed to .vendored/install as arguments, never through
# a shell. GH_TOKEN is CICD_WRITE_TOKEN (the job declares it), else the
# workflow's own GITHUB_TOKEN. No token is ever printed.
set -euo pipefail

export GH_TOKEN="${CICD_WRITE_TOKEN:-${GITHUB_TOKEN:-}}"
ARGS=("${CICD_INPUT_VENDOR:-all}" --version "${CICD_INPUT_VERSION:-latest}"
      --pr --deps=install)
if [ "${CICD_INPUT_PRIVATE:-false}" = "true" ]; then
    ARGS+=(--private)
fi
exec python3 .vendored/install "${ARGS[@]}"
