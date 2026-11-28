#!/usr/bin/env bats
# Tests of ci/update-vendored.sh: python3 .vendored/install with the job's
# declared inputs as arguments, and GH_TOKEN from the declared secret. The
# python3 is a stub that records each argument on a line of its own and the
# GH_TOKEN it was given: nothing is installed and no network is reached.

load helpers

setup() {
    sandbox
    ARGS_LOG="$BATS_TEST_TMPDIR/args.log"
    TOKEN_LOG="$BATS_TEST_TMPDIR/token.log"
    export ARGS_LOG TOKEN_LOG
    stub python3 'printf "%s\n" "$@" > "$ARGS_LOG"
printf "%s\n" "${GH_TOKEN-unset}" > "$TOKEN_LOG"'
}

# args - the arguments python3 was given, one per line.
args() {
    cat "$ARGS_LOG"
}

@test "defaults update every vendor to latest with a pull request" {
    run bash "$ROOT/ci/update-vendored.sh"
    [ "$status" -eq 0 ]
    [ "$(args)" = "$(printf '%s\n' .vendored/install all --version latest --pr --deps=install)" ]
}

@test "the vendor and version inputs are passed" {
    export CICD_INPUT_VENDOR=mangimangi/git-semver CICD_INPUT_VERSION=v1.2.0
    run bash "$ROOT/ci/update-vendored.sh"
    [ "$status" -eq 0 ]
    [ "$(args)" = "$(printf '%s\n' .vendored/install mangimangi/git-semver --version v1.2.0 --pr --deps=install)" ]
}

@test "--private only when the private input is true" {
    CICD_INPUT_PRIVATE=true run bash "$ROOT/ci/update-vendored.sh"
    [ "$status" -eq 0 ]
    [ "$(args | sed -n '$p')" = "--private" ]
    local value
    for value in false TRUE yes ""; do
        CICD_INPUT_PRIVATE="$value" run bash "$ROOT/ci/update-vendored.sh"
        [ "$status" -eq 0 ]
        ! args | grep -qx -- --private
    done
}

@test "GH_TOKEN is CICD_WRITE_TOKEN over GITHUB_TOKEN" {
    CICD_WRITE_TOKEN=write_token GITHUB_TOKEN=ghs_token \
        run bash "$ROOT/ci/update-vendored.sh"
    [ "$(cat "$TOKEN_LOG")" = "write_token" ]
}

@test "VENDOR_PAT is not read" {
    VENDOR_PAT=pat_token GITHUB_TOKEN=ghs_token run bash "$ROOT/ci/update-vendored.sh"
    [ "$(cat "$TOKEN_LOG")" = "ghs_token" ]
}

@test "GH_TOKEN is the workflow's GITHUB_TOKEN without the declared secrets" {
    GITHUB_TOKEN=ghs_token run bash "$ROOT/ci/update-vendored.sh"
    [ "$(cat "$TOKEN_LOG")" = "ghs_token" ]
}

@test "GH_TOKEN is empty when no token is set" {
    run bash "$ROOT/ci/update-vendored.sh"
    [ "$status" -eq 0 ]
    [ "$(cat "$TOKEN_LOG")" = "" ]
}

@test "no token is printed" {
    CICD_WRITE_TOKEN=ghp_FAKEwrite0123 \
        GITHUB_TOKEN=ghs_FAKE0123 run bash "$ROOT/ci/update-vendored.sh"
    [ "$status" -eq 0 ]
    [[ "$output" != *FAKE* ]]
}

@test "inputs arrive verbatim as arguments, never through a shell" {
    CICD_INPUT_VENDOR='$(touch pwned); x' CICD_INPUT_VERSION='`touch pwned2` y' \
        run bash "$ROOT/ci/update-vendored.sh"
    [ "$status" -eq 0 ]
    [ "$(args | sed -n 2p)" = '$(touch pwned); x' ]
    [ "$(args | sed -n 4p)" = '`touch pwned2` y' ]
    [ "$(args | grep -c '')" -eq 6 ]
    [ ! -e pwned ]
    [ ! -e pwned2 ]
}

@test "the exit status of .vendored/install is the script's" {
    stub python3 'exit 3'
    run bash "$ROOT/ci/update-vendored.sh"
    [ "$status" -eq 3 ]
}
