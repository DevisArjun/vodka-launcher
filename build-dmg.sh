#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd -P)"
cd "$ROOT"

VERSION="${1:-1.1.0}"
APP_NAME="VODKA Launcher"
APP_DIR="$ROOT/build/${APP_NAME}.app"
DMG_NAME="VODKA-Launcher-${VERSION}-arm64.dmg"
DMG_PATH="$ROOT/build/${DMG_NAME}"
SHA_PATH="${DMG_PATH}.sha256"

if [ "${SKIP_APP_BUILD:-0}" != "1" ] || [ ! -d "$APP_DIR" ]; then
  "$ROOT/build-app.sh"
fi

STAGE_DIR="$(mktemp -d)"
trap 'rm -rf "$STAGE_DIR"' EXIT

cp -a "$APP_DIR" "$STAGE_DIR/"
ln -s /Applications "$STAGE_DIR/Applications"

rm -f "$DMG_PATH" "$SHA_PATH"
echo "Creating $DMG_PATH..."
hdiutil create \
  -volname "$APP_NAME" \
  -srcfolder "$STAGE_DIR" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

hdiutil verify "$DMG_PATH"
(cd "$ROOT/build" && shasum -a 256 "$DMG_NAME" > "$SHA_PATH")

echo "Built DMG: $DMG_PATH"
cat "$SHA_PATH"
