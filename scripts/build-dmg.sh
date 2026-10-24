#!/usr/bin/env bash
# Packs dist/Weightless.app into dist/Weightless.dmg, a disk image whose window shows the
# app beside a shortcut to Applications, so people install it by dragging one onto the other.
# Uses create-dmg for a neat window layout when it is installed, otherwise macOS's own hdiutil.
# Usage: scripts/build-dmg.sh   (run scripts/build-app.sh first)
set -euo pipefail
cd "$(dirname "$0")/.."

APP="dist/Weightless.app"
DMG="dist/Weightless.dmg"
[ -d "$APP" ] || { echo "Missing $APP. Run scripts/build-app.sh first." >&2; exit 1; }
rm -f "$DMG"

if command -v create-dmg >/dev/null; then
  create-dmg \
    --volname "Weightless" \
    --window-size 540 360 \
    --icon-size 112 \
    --icon "Weightless.app" 140 170 \
    --app-drop-link 400 170 \
    --hide-extension "Weightless.app" \
    --no-internet-enable \
    "$DMG" "$APP"
else
  STAGE="$(mktemp -d)"
  trap 'rm -rf "$STAGE"' EXIT
  cp -R "$APP" "$STAGE/"
  ln -s /Applications "$STAGE/Applications"
  hdiutil create -quiet -volname "Weightless" -srcfolder "$STAGE" -fs HFS+ -format UDZO "$DMG"
fi

echo "Built $DMG"
