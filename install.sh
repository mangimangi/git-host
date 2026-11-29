#!/bin/bash
# git-host/install.sh - install or update git-host in a project
#
# Usage:
#   install.sh [<version>]
#
# Environment (git-vendored's install contract):
#   VENDOR_CHECKOUT    - Absolute path of the git-host checkout git-vendored
#                        made at the version to install (falls back to the
#                        directory holding this script)
#   VENDOR_INSTALL_DIR - Where to install (defaults to .vendored/pkg/git-host)
#   VENDOR_MANIFEST    - Path to write the list of installed files (optional)
#
# Copies from the checkout only: no platform API, no network.
#
# Behavior:
#   - Installs $VENDOR_INSTALL_DIR/git-host (executable), the checkout's
#     VERSION beside it (when it has one; `git-host --version` prints it), and
#     every file under the checkout's templates/ (when it has one) at the same
#     relative path
#   - Writes the manifest listing exactly the installed files, one path per
#     line, as given (relative to the repository when VENDOR_INSTALL_DIR is)
#   - Installs no workflow and writes no git-host.json
set -euo pipefail

CHECKOUT="${VENDOR_CHECKOUT:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
INSTALL_DIR="${VENDOR_INSTALL_DIR:-.vendored/pkg/git-host}"
INSTALL_DIR="${INSTALL_DIR%/}"

if [ ! -f "$CHECKOUT/git-host" ]; then
    echo "install.sh: $CHECKOUT has no git-host" >&2
    exit 1
fi

# What is shipped, relative to the checkout: git-host, VERSION, then
# templates/**.
SHIPPED=(git-host)
if [ -f "$CHECKOUT/VERSION" ]; then
    SHIPPED+=(VERSION)
fi
if [ -d "$CHECKOUT/templates" ]; then
    while IFS= read -r f; do
        SHIPPED+=("${f#"$CHECKOUT"/}")
    done < <(find "$CHECKOUT/templates" -type f | LC_ALL=C sort)
fi

INSTALLED_FILES=()
for f in "${SHIPPED[@]}"; do
    mkdir -p "$(dirname "$INSTALL_DIR/$f")"
    cp "$CHECKOUT/$f" "$INSTALL_DIR/$f.tmp"
    mv "$INSTALL_DIR/$f.tmp" "$INSTALL_DIR/$f"
    INSTALLED_FILES+=("$INSTALL_DIR/$f")
done
chmod +x "$INSTALL_DIR/git-host"
echo "Installed ${#INSTALLED_FILES[@]} file(s) into $INSTALL_DIR"

# Write the manifest when the framework asks for one.
if [ -n "${VENDOR_MANIFEST:-}" ]; then
    : > "$VENDOR_MANIFEST.tmp"
    for f in "${INSTALLED_FILES[@]}"; do
        printf '%s\n' "$f" >> "$VENDOR_MANIFEST.tmp"
    done
    mv "$VENDOR_MANIFEST.tmp" "$VENDOR_MANIFEST"
fi
