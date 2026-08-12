#!/usr/bin/env bash
set -euo pipefail
PATH="/usr/bin:/bin:/usr/sbin:/sbin"
export PATH

if [[ $# -ne 1 ]]; then
  echo "usage: $0 <HoverShot.app>" >&2
  exit 2
fi

APP_NAME="HoverShot"
EXPECTED_BUNDLE_ID="com.github.BroderickHigby.HoverShot"
LEGACY_BUNDLE_ID="local.broderickhigby.HoverShot"
SOURCE_APP="$1"
INSTALL_DIR="${HOVERSHOT_INSTALL_DIR:-$HOME/Applications}"
INSTALLED_APP="$INSTALL_DIR/$APP_NAME.app"

source_id="$(/usr/bin/defaults read "$SOURCE_APP/Contents/Info" CFBundleIdentifier 2>/dev/null || true)"
if [[ "$source_id" != "$EXPECTED_BUNDLE_ID" ]]; then
  echo "Refusing to install an app with an unexpected bundle identifier." >&2
  exit 1
fi
/usr/bin/codesign --verify --deep --strict "$SOURCE_APP"

if [[ -L "$INSTALL_DIR" || -L "$INSTALLED_APP" ]]; then
  echo "Refusing to install through a symbolic link." >&2
  exit 1
fi
if [[ -e "$INSTALLED_APP" ]]; then
  existing_id="$(/usr/bin/defaults read "$INSTALLED_APP/Contents/Info" CFBundleIdentifier 2>/dev/null || true)"
  if [[ "$existing_id" != "$EXPECTED_BUNDLE_ID" && "$existing_id" != "$LEGACY_BUNDLE_ID" ]]; then
    echo "Refusing to replace $INSTALLED_APP because it is not HoverShot." >&2
    exit 1
  fi
fi

/usr/bin/pkill -x "$APP_NAME" >/dev/null 2>&1 || true
/bin/mkdir -p "$INSTALL_DIR"
/bin/rm -rf "$INSTALLED_APP"
/usr/bin/ditto "$SOURCE_APP" "$INSTALLED_APP"
/usr/bin/codesign --verify --deep --strict "$INSTALLED_APP"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
"$LSREGISTER" -u "$SOURCE_APP" >/dev/null 2>&1 || true
"$LSREGISTER" -f "$INSTALLED_APP"
echo "$INSTALLED_APP"
