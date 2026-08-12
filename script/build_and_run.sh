#!/usr/bin/env bash
set -euo pipefail
PATH="/usr/bin:/bin:/usr/sbin:/sbin"
export PATH

MODE="${1:-run}"
APP_NAME="HoverShot"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALLED_APP="${HOVERSHOT_INSTALL_DIR:-$HOME/Applications}/$APP_NAME.app"

/usr/bin/pkill -x "$APP_NAME" >/dev/null 2>&1 || true
"$ROOT_DIR/script/build_app.sh" --debug
"$ROOT_DIR/script/install_bundle.sh" "$ROOT_DIR/dist/$APP_NAME.app" >/dev/null
/bin/rm -rf "$ROOT_DIR/dist/$APP_NAME.app"

open_app() {
  /usr/bin/open -n "$INSTALLED_APP"
}

case "$MODE" in
  run)
    open_app
    ;;
  --debug|debug)
    /usr/bin/lldb -- "$INSTALLED_APP/Contents/MacOS/$APP_NAME"
    ;;
  --logs|logs)
    open_app
    /usr/bin/log stream --info --style compact --predicate "process == \"$APP_NAME\""
    ;;
  --telemetry|telemetry)
    open_app
    /usr/bin/log stream --info --style compact --predicate 'process == "HoverShot"'
    ;;
  --verify|verify)
    open_app
    sleep 1
    /usr/bin/pgrep -x "$APP_NAME" >/dev/null
    ;;
  *)
    echo "usage: $0 [run|--debug|--logs|--telemetry|--verify]" >&2
    exit 2
    ;;
esac
