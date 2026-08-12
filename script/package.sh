#!/usr/bin/env bash
set -euo pipefail
PATH="/usr/bin:/bin:/usr/sbin:/sbin"
export PATH

NOTARIZE=0
if [[ "${1:-}" == "--notarize" ]]; then
  NOTARIZE=1
elif [[ $# -gt 0 ]]; then
  echo "usage: $0 [--notarize]" >&2
  exit 2
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="HoverShot"
VERSION="${HOVERSHOT_VERSION:-0.1.0}"
ARCHIVE="$ROOT_DIR/dist/$APP_NAME-$VERSION-universal.zip"
CHECKSUM="$ARCHIVE.sha256"

if [[ "$NOTARIZE" -eq 1 ]]; then
  : "${HOVERSHOT_SIGNING_IDENTITY:?Set HOVERSHOT_SIGNING_IDENTITY to a Developer ID Application identity}"
  : "${HOVERSHOT_NOTARY_PROFILE:?Set HOVERSHOT_NOTARY_PROFILE to a notarytool keychain profile}"
  : "${HOVERSHOT_TEAM_ID:?Set HOVERSHOT_TEAM_ID to the expected Apple Developer Team ID}"
  if [[ "$HOVERSHOT_SIGNING_IDENTITY" != "Developer ID Application:"* ]]; then
    echo "Notarized releases require a Developer ID Application identity." >&2
    exit 2
  fi
fi

"$ROOT_DIR/script/build_app.sh" --release --universal

if [[ "$NOTARIZE" -eq 1 ]]; then
  ACTUAL_TEAM_ID="$(/usr/bin/codesign -dvvv "$ROOT_DIR/dist/$APP_NAME.app" 2>&1 | /usr/bin/awk -F= '/^TeamIdentifier=/{print $2; exit}')"
  if [[ "$ACTUAL_TEAM_ID" != "$HOVERSHOT_TEAM_ID" ]]; then
    echo "Signed app TeamIdentifier $ACTUAL_TEAM_ID does not match expected team $HOVERSHOT_TEAM_ID." >&2
    exit 1
  fi
fi
rm -f "$ARCHIVE" "$CHECKSUM"
/usr/bin/ditto -c -k --keepParent "$ROOT_DIR/dist/$APP_NAME.app" "$ARCHIVE"

if [[ "$NOTARIZE" -eq 1 ]]; then
  /usr/bin/xcrun notarytool submit "$ARCHIVE" --keychain-profile "$HOVERSHOT_NOTARY_PROFILE" --wait
  /usr/bin/xcrun stapler staple "$ROOT_DIR/dist/$APP_NAME.app"
  rm -f "$ARCHIVE"
  /usr/bin/ditto -c -k --keepParent "$ROOT_DIR/dist/$APP_NAME.app" "$ARCHIVE"
fi

(cd "$(dirname "$ARCHIVE")" && /usr/bin/shasum -a 256 "$(basename "$ARCHIVE")" >"$(basename "$CHECKSUM")")
/usr/bin/file "$ROOT_DIR/dist/$APP_NAME.app/Contents/MacOS/$APP_NAME"
/usr/bin/codesign --verify --deep --strict --verbose=2 "$ROOT_DIR/dist/$APP_NAME.app"
echo "$ARCHIVE"
echo "$CHECKSUM"
