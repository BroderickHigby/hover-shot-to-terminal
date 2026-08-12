#!/usr/bin/env bash
set -euo pipefail
PATH="/usr/bin:/bin:/usr/sbin:/sbin"
export PATH

APP_NAME="HoverShot"
EXPECTED_BUNDLE_ID="com.github.BroderickHigby.HoverShot"
INSTALL_DIR="${HOVERSHOT_INSTALL_DIR:-$HOME/Applications}"
INSTALLED_APP="$INSTALL_DIR/$APP_NAME.app"

if [[ ! -d "$INSTALLED_APP" ]]; then
  echo "HoverShot is not installed at $INSTALLED_APP"
  exit 0
fi

installed_id="$(/usr/bin/defaults read "$INSTALLED_APP/Contents/Info" CFBundleIdentifier 2>/dev/null || true)"
if [[ "$installed_id" != "$EXPECTED_BUNDLE_ID" ]]; then
  echo "Refusing to remove $INSTALLED_APP because its bundle identifier is unexpected." >&2
  exit 1
fi

/usr/bin/pkill -x "$APP_NAME" >/dev/null 2>&1 || true
TRASH_TARGET="$HOME/.Trash/$APP_NAME-$(/bin/date +%Y%m%d-%H%M%S).app"
/bin/mv "$INSTALLED_APP" "$TRASH_TARGET"
echo "Moved HoverShot to $TRASH_TARGET (recoverable until Trash is emptied)."
