#!/usr/bin/env bash
set -euo pipefail
PATH="/usr/bin:/bin:/usr/sbin:/sbin"
export PATH

CONFIGURATION="release"
UNIVERSAL=0

while (($#)); do
  case "$1" in
    --debug)
      CONFIGURATION="debug"
      ;;
    --release)
      CONFIGURATION="release"
      ;;
    --universal)
      UNIVERSAL=1
      ;;
    *)
      echo "usage: $0 [--debug|--release] [--universal]" >&2
      exit 2
      ;;
  esac
  shift
done

APP_NAME="HoverShot"
BUNDLE_ID="com.github.BroderickHigby.HoverShot"
VERSION="${HOVERSHOT_VERSION:-0.1.0}"
BUILD_NUMBER="${HOVERSHOT_BUILD_NUMBER:-1}"
if [[ -n "${HOVERSHOT_SIGNING_IDENTITY:-}" ]]; then
  SIGNING_IDENTITY="$HOVERSHOT_SIGNING_IDENTITY"
else
  SIGNING_IDENTITY="$(/usr/bin/git -C "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)" config --local --get hovershot.signingIdentity 2>/dev/null || true)"
  SIGNING_IDENTITY="${SIGNING_IDENTITY:--}"
fi

if [[ ! "$VERSION" =~ ^[0-9]+(\.[0-9]+){1,2}([.-][A-Za-z0-9]+)*$ ]]; then
  echo "HOVERSHOT_VERSION must be a release-style version such as 0.1.0." >&2
  exit 2
fi
if [[ ! "$BUILD_NUMBER" =~ ^[1-9][0-9]*$ ]]; then
  echo "HOVERSHOT_BUILD_NUMBER must be a positive integer." >&2
  exit 2
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
APP_CONTENTS="$APP_BUNDLE/Contents"
APP_MACOS="$APP_CONTENTS/MacOS"
APP_RESOURCES="$APP_CONTENTS/Resources"
APP_BINARY="$APP_MACOS/$APP_NAME"
INFO_PLIST="$APP_CONTENTS/Info.plist"
SWIFT_BIN="$(/usr/bin/xcrun --find swift)"

mkdir -p "$DIST_DIR"
if [[ -L "$DIST_DIR" ]]; then
  echo "Refusing to use a symbolic link as the dist directory." >&2
  exit 1
fi
PHYSICAL_DIST="$(cd -P "$DIST_DIR" && pwd)"
PHYSICAL_ROOT="$(cd -P "$ROOT_DIR" && pwd)"
if [[ "$PHYSICAL_DIST" != "$PHYSICAL_ROOT/dist" ]]; then
  echo "The dist directory resolves outside the repository." >&2
  exit 1
fi

if [[ "$UNIVERSAL" -eq 1 ]]; then
  "$SWIFT_BIN" build --package-path "$ROOT_DIR" -c "$CONFIGURATION" --arch x86_64 --arch arm64
  if [[ "$CONFIGURATION" == "release" ]]; then
    PRODUCT_CONFIGURATION="Release"
  else
    PRODUCT_CONFIGURATION="Debug"
  fi
  BUILD_BINARY="$ROOT_DIR/.build/apple/Products/$PRODUCT_CONFIGURATION/$APP_NAME"
else
  "$SWIFT_BIN" build --package-path "$ROOT_DIR" -c "$CONFIGURATION"
  BUILD_BINARY="$("$SWIFT_BIN" build --package-path "$ROOT_DIR" -c "$CONFIGURATION" --show-bin-path)/$APP_NAME"
fi

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_MACOS" "$APP_RESOURCES"
cp "$BUILD_BINARY" "$APP_BINARY"
cp "$ROOT_DIR/support/Info.plist" "$INFO_PLIST"
cp "$ROOT_DIR/support/HoverShot.icns" "$APP_RESOURCES/HoverShot.icns"
chmod 755 "$APP_BINARY"

/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $BUNDLE_ID" "$INFO_PLIST"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$INFO_PLIST"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$INFO_PLIST"

if [[ "$SIGNING_IDENTITY" == "-" ]]; then
  /usr/bin/codesign --force --options runtime --sign - --identifier "$BUNDLE_ID" "$APP_BUNDLE"
elif [[ "$SIGNING_IDENTITY" == "Apple Development:"* ]]; then
  /usr/bin/codesign --force --options runtime --sign "$SIGNING_IDENTITY" --identifier "$BUNDLE_ID" "$APP_BUNDLE"
else
  /usr/bin/codesign --force --options runtime --timestamp --sign "$SIGNING_IDENTITY" --identifier "$BUNDLE_ID" "$APP_BUNDLE"
fi

/usr/bin/codesign --verify --deep --strict "$APP_BUNDLE"
echo "$APP_BUNDLE"
