#!/usr/bin/env bats
# Tests of install.sh: it copies git-host, VERSION and templates/** from the checkout
# git-vendored made (VENDOR_CHECKOUT) into the install dir and writes the
# manifest git-vendored reads. The checkout is a local git repository made in
# the test's own directory, and the install runs in a scratch git
# repository: no network.

load helpers

# g ARGS - git with no host config.
g() {
    GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 \
        git -c user.name=Test -c user.email=test@example.invalid \
            -c commit.gpgsign=false "$@"
}

# A checkout holding this repository's shipped files (git-host, VERSION,
# templates/).
make_checkout() {
    CHECKOUT="$BATS_TEST_TMPDIR/checkout"
    mkdir -p "$CHECKOUT"
    cp "$ROOT/git-host" "$ROOT/install.sh" "$ROOT/VERSION" "$CHECKOUT/"
    if [ -d "$ROOT/templates" ]; then
        cp -R "$ROOT/templates" "$CHECKOUT/templates"
    fi
    g -C "$CHECKOUT" init --quiet --initial-branch=trunk
    g -C "$CHECKOUT" add -A
    g -C "$CHECKOUT" commit --quiet -m checkout
}

# same A B - succeed when files A and B have the same content.
same() {
    [ "$(cat "$1"; echo .)" = "$(cat "$2"; echo .)" ] || {
        echo "$1 and $2 differ" >&2
        return 1
    }
}

# expected_manifest DIR - the files the checkout ships, under DIR, sorted.
expected_manifest() {
    {
        printf '%s/git-host\n' "$1"
        if [ -f "$CHECKOUT/VERSION" ]; then
            printf '%s/VERSION\n' "$1"
        fi
        if [ -d "$CHECKOUT/templates" ]; then
            (cd "$CHECKOUT" && find templates -type f) | sed "s|^|$1/|"
        fi
    } | LC_ALL=C sort
}

setup() {
    sandbox
    # git for making the checkout and the scratch repository only.
    ln -sf "$(PATH=/usr/local/bin:/usr/bin:/bin command -v git)" "$SYSBIN/git"
    make_checkout
    g init --quiet --initial-branch=trunk
    export VENDOR_CHECKOUT="$CHECKOUT"
    export VENDOR_INSTALL_DIR=.vendored/pkg/git-host
    export VENDOR_MANIFEST="$BATS_TEST_TMPDIR/manifest"
}

@test "installs git-host, executable, and the manifest lists exactly the installed files" {
    run bash "$CHECKOUT/install.sh" 0.0.0
    [ "$status" -eq 0 ]
    [ -x .vendored/pkg/git-host/git-host ]
    same "$CHECKOUT/git-host" .vendored/pkg/git-host/git-host
    [ "$(LC_ALL=C sort "$VENDOR_MANIFEST")" = "$(expected_manifest .vendored/pkg/git-host)" ]
    # No more files than the manifest lists.
    [ "$(find .vendored -type f | sed 's|^\./||' | LC_ALL=C sort)" = "$(LC_ALL=C sort "$VENDOR_MANIFEST")" ]
    # The installed copy runs.
    ln -sf "$(PATH=/usr/local/bin:/usr/bin:/bin command -v python3)" "$SYSBIN/python3"
    run .vendored/pkg/git-host/git-host --help
    [ "$status" -eq 0 ]
    [[ "$output" == "usage: git-host"* ]]
}

@test "installs the format schemas, listed in the manifest" {
    run bash "$CHECKOUT/install.sh"
    [ "$status" -eq 0 ]
    same "$ROOT/templates/requires.schema" .vendored/pkg/git-host/templates/requires.schema
    same "$ROOT/templates/policy.schema" .vendored/pkg/git-host/templates/policy.schema
    grep -qxF .vendored/pkg/git-host/templates/requires.schema "$VENDOR_MANIFEST"
    grep -qxF .vendored/pkg/git-host/templates/policy.schema "$VENDOR_MANIFEST"
}

@test "installs every file under templates/ at its relative path" {
    mkdir -p "$CHECKOUT/templates/sub"
    echo one > "$CHECKOUT/templates/a.schema"
    echo two > "$CHECKOUT/templates/sub/b.json"
    run bash "$CHECKOUT/install.sh"
    [ "$status" -eq 0 ]
    [ "$(cat .vendored/pkg/git-host/templates/a.schema)" = one ]
    [ "$(cat .vendored/pkg/git-host/templates/sub/b.json)" = two ]
    [ "$(LC_ALL=C sort "$VENDOR_MANIFEST")" = "$(expected_manifest .vendored/pkg/git-host)" ]
    grep -qxF .vendored/pkg/git-host/templates/a.schema "$VENDOR_MANIFEST"
    grep -qxF .vendored/pkg/git-host/templates/sub/b.json "$VENDOR_MANIFEST"
}

@test "a checkout without templates/ installs git-host and VERSION alone" {
    rm -rf "$CHECKOUT/templates"
    run bash "$CHECKOUT/install.sh"
    [ "$status" -eq 0 ]
    [ "$(cat "$VENDOR_MANIFEST")" = "$(printf '%s\n' .vendored/pkg/git-host/git-host .vendored/pkg/git-host/VERSION)" ]
}

@test "installs VERSION beside git-host, listed in the manifest" {
    run bash "$CHECKOUT/install.sh"
    [ "$status" -eq 0 ]
    same "$ROOT/VERSION" .vendored/pkg/git-host/VERSION
    grep -qxF .vendored/pkg/git-host/VERSION "$VENDOR_MANIFEST"
    [ ! -x .vendored/pkg/git-host/VERSION ]
}

@test "the installed git-host --version prints the version it was installed at" {
    echo 9.8.7 > "$CHECKOUT/VERSION"
    run bash "$CHECKOUT/install.sh" 9.8.7
    [ "$status" -eq 0 ]
    ln -sf "$(PATH=/usr/local/bin:/usr/bin:/bin command -v python3)" "$SYSBIN/python3"
    run .vendored/pkg/git-host/git-host --version
    [ "$status" -eq 0 ]
    [ "$output" = 9.8.7 ]
    # Run from elsewhere, it still reads the VERSION beside it.
    mkdir elsewhere
    cd elsewhere
    run ../.vendored/pkg/git-host/git-host --version
    [ "$output" = 9.8.7 ]
}

@test "a checkout without VERSION installs none" {
    rm "$CHECKOUT/VERSION"
    run bash "$CHECKOUT/install.sh"
    [ "$status" -eq 0 ]
    [ ! -e .vendored/pkg/git-host/VERSION ]
    ! grep -qxF .vendored/pkg/git-host/VERSION "$VENDOR_MANIFEST"
}

@test "VENDOR_INSTALL_DIR defaults to .vendored/pkg/git-host" {
    unset VENDOR_INSTALL_DIR
    run bash "$CHECKOUT/install.sh"
    [ "$status" -eq 0 ]
    [ -x .vendored/pkg/git-host/git-host ]
    grep -qxF .vendored/pkg/git-host/git-host "$VENDOR_MANIFEST"
}

@test "VENDOR_CHECKOUT defaults to the directory holding install.sh" {
    unset VENDOR_CHECKOUT
    run bash "$CHECKOUT/install.sh"
    [ "$status" -eq 0 ]
    same "$CHECKOUT/git-host" .vendored/pkg/git-host/git-host
}

@test "an update replaces the installed files" {
    run bash "$CHECKOUT/install.sh"
    echo "# changed" >> "$CHECKOUT/git-host"
    run bash "$CHECKOUT/install.sh"
    [ "$status" -eq 0 ]
    same "$CHECKOUT/git-host" .vendored/pkg/git-host/git-host
    [ ! -e .vendored/pkg/git-host/git-host.tmp ]
}

@test "without VENDOR_MANIFEST no manifest is written" {
    unset VENDOR_MANIFEST
    run bash "$CHECKOUT/install.sh"
    [ "$status" -eq 0 ]
    [ ! -e "$BATS_TEST_TMPDIR/manifest" ]
    [ ! -e "$BATS_TEST_TMPDIR/manifest.tmp" ]
}

@test "fails, writing nothing, when the checkout has no git-host" {
    rm "$CHECKOUT/git-host"
    run bash "$CHECKOUT/install.sh"
    [ "$status" -eq 1 ]
    [[ "$output" == *"install.sh: $CHECKOUT has no git-host"* ]]
    [ ! -e .vendored ]
    [ ! -e "$VENDOR_MANIFEST" ]
}

@test "reaches no network: no curl, gh or platform API is called" {
    stub curl 'exit 1'
    stub gh 'exit 1'
    run bash "$CHECKOUT/install.sh"
    [ "$status" -eq 0 ]
    not_logged "curl"
    not_logged "gh"
}
