#!/usr/bin/env bats
# Tests of ci/remove-vendored.sh: python3 .vendored/remove <vendor> --pr with
# the job's declared vendor input as one argument, and GH_TOKEN from the
# declared secret. The python3 is a stand-in that records each argument on a
# line of its own and the tokens it was given: nothing is removed and no
# network is reached.

load helpers

setup() {
    sandbox
    ARGS_LOG="$BATS_TEST_TMPDIR/args.log"
    TOKEN_LOG="$BATS_TEST_TMPDIR/token.log"
    export ARGS_LOG TOKEN_LOG
    stub python3 'printf "%s\n" "$@" > "$ARGS_LOG"
printf "%s\n" "${GH_TOKEN-unset}" "${CICD_WRITE_TOKEN-unset}" > "$TOKEN_LOG"'
}

# args - the arguments python3 was given, one per line.
args() {
    cat "$ARGS_LOG"
}

@test "the vendor reaches .vendored/remove as one argument, with --pr" {
    CICD_INPUT_VENDOR=git-deps run bash "$ROOT/ci/remove-vendored.sh"
    [ "$status" -eq 0 ]
    [ "$(args)" = "$(printf '%s\n' .vendored/remove git-deps --pr)" ]
}

@test "a value with spaces or shell characters is passed verbatim and nothing is executed" {
    local value
    for value in 'git deps' '$(touch pwned); x' '`touch pwned2` y' 'a;touch pwned3' "it's \"q\" | touch pwned4"; do
        CICD_INPUT_VENDOR="$value" run bash "$ROOT/ci/remove-vendored.sh"
        [ "$status" -eq 0 ]
        [ "$(args | grep -c '')" -eq 3 ]
        [ "$(args | sed -n 2p)" = "$value" ]
        [ "$(args | sed -n 3p)" = "--pr" ]
    done
    [ ! -e pwned ]
    [ ! -e pwned2 ]
    [ ! -e pwned3 ]
    [ ! -e pwned4 ]
}

@test "an empty vendor is refused, and .vendored/remove is not run" {
    CICD_INPUT_VENDOR= run bash "$ROOT/ci/remove-vendored.sh"
    [ "$status" -ne 0 ]
    [[ "$output" == *"no vendor given"* ]]
    [ ! -e "$ARGS_LOG" ]
    not_logged python3
}

@test "an unset vendor is refused, and .vendored/remove is not run" {
    run bash "$ROOT/ci/remove-vendored.sh"
    [ "$status" -ne 0 ]
    [[ "$output" == *"no vendor given"* ]]
    not_logged python3
}

@test "the write token reaches .vendored/remove, and GH_TOKEN is it over GITHUB_TOKEN" {
    CICD_INPUT_VENDOR=git-deps CICD_WRITE_TOKEN=write_token GITHUB_TOKEN=ghs_token \
        run bash "$ROOT/ci/remove-vendored.sh"
    [ "$status" -eq 0 ]
    [ "$(cat "$TOKEN_LOG")" = "$(printf '%s\n' write_token write_token)" ]
}

@test "GH_TOKEN is the workflow's GITHUB_TOKEN without the declared secret" {
    CICD_INPUT_VENDOR=git-deps GITHUB_TOKEN=ghs_token run bash "$ROOT/ci/remove-vendored.sh"
    [ "$(cat "$TOKEN_LOG")" = "$(printf '%s\n' ghs_token unset)" ]
}

@test "no token is printed" {
    CICD_INPUT_VENDOR=git-deps CICD_WRITE_TOKEN=ghp_FAKEwrite0123 \
        GITHUB_TOKEN=ghs_FAKE0123 run bash "$ROOT/ci/remove-vendored.sh"
    [ "$status" -eq 0 ]
    [[ "$output" != *FAKE* ]]
    CICD_INPUT_VENDOR= CICD_WRITE_TOKEN=ghp_FAKEwrite0123 \
        GITHUB_TOKEN=ghs_FAKE0123 run bash "$ROOT/ci/remove-vendored.sh"
    [ "$status" -ne 0 ]
    [[ "$output" != *FAKE* ]]
}

@test "the exit status of .vendored/remove is the script's" {
    stub python3 'exit 3'
    CICD_INPUT_VENDOR=git-deps run bash "$ROOT/ci/remove-vendored.sh"
    [ "$status" -eq 3 ]
}
