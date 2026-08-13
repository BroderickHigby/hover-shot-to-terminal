#!/usr/bin/env bash
set -euo pipefail
PATH="/usr/bin:/bin:/usr/sbin:/sbin"
export PATH

REPOSITORY_URL="https://github.com/BroderickHigby/hover-shot-to-terminal.git"

if ! /usr/bin/xcode-select -p >/dev/null 2>&1; then
  echo "HoverShot needs Apple's free Command Line Tools to build securely on this Mac."
  /usr/bin/xcode-select --install >/dev/null 2>&1 || true
  echo "Finish the Apple installer, then run this HoverShot installer again."
  exit 1
fi

INSTALL_ROOT="$(/usr/bin/mktemp -d /tmp/hovershot-install.XXXXXX)"
SOURCE_DIR="$INSTALL_ROOT/hover-shot-to-terminal"

cleanup() {
  /bin/rm -rf "$INSTALL_ROOT"
}
trap cleanup EXIT

echo "Downloading HoverShot source…"
/usr/bin/git clone --depth 1 "$REPOSITORY_URL" "$SOURCE_DIR"

echo "Building a universal Intel + Apple Silicon app…"
/usr/bin/make -C "$SOURCE_DIR" install

echo
echo "HoverShot is installed in $HOME/Applications and its setup guide is open."
