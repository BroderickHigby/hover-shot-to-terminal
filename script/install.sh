#!/usr/bin/env bash
set -euo pipefail
PATH="/usr/bin:/bin:/usr/sbin:/sbin"
export PATH

APP_NAME="HoverShot"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALL_DIR="${HOVERSHOT_INSTALL_DIR:-$HOME/Applications}"
INSTALLED_APP="$INSTALL_DIR/$APP_NAME.app"

"$ROOT_DIR/script/build_app.sh" --release --universal
"$ROOT_DIR/script/install_bundle.sh" "$ROOT_DIR/dist/$APP_NAME.app" >/dev/null
/bin/rm -rf "$ROOT_DIR/dist/$APP_NAME.app"
/usr/bin/open -n "$INSTALLED_APP"

echo "Installed and launched $INSTALLED_APP"
echo "Press Control-Option-S and approve the two macOS privacy prompts on first use."
echo "If macOS asks you to add an app manually, select $INSTALL_DIR/$APP_NAME.app."
