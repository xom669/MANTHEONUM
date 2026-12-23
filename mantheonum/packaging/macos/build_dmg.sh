#!/usr/bin/env bash
set -euo pipefail

# Build release macOS app first:
#   flutter build macos --release
APP_PATH="build/macos/Build/Products/Release/mantheonum.app"
DMG_PATH="build/macos/MANTHEONUM.dmg"
STAGING_DIR="$(mktemp -d)"

trap 'rm -rf "$STAGING_DIR"' EXIT

if [[ ! -d "$APP_PATH" ]]; then
  echo "App bundle not found at $APP_PATH. Run 'flutter build macos --release' first."
  exit 1
fi

cp -R "$APP_PATH" "$STAGING_DIR/MANTHEONUM.app"
ln -s /Applications "$STAGING_DIR/Applications"

hdiutil create \
  -volname "MANTHEONUM" \
  -srcfolder "$STAGING_DIR" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

echo "Created $DMG_PATH"
