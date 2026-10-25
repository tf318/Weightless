#!/usr/bin/env bash
# Packs dist/Weightless.app into dist/Weightless.dmg. Opening the disk image shows the app
# beside a shortcut to Applications, over a background with an arrow and a short hint.
# Uses only tools built into macOS. Finder lays out the window, so the first run may ask
# for permission to control Finder.
# Usage: scripts/build-dmg.sh   (run scripts/build-app.sh first)
set -euo pipefail
cd "$(dirname "$0")/.."

APP="dist/Weightless.app"
DMG="dist/Weightless.dmg"
VOLUME="Weightless"
[ -d "$APP" ] || { echo "Missing $APP. Run scripts/build-app.sh first." >&2; exit 1; }

WORK="$(mktemp -d)"
trap 'hdiutil detach -quiet "/Volumes/$VOLUME" 2>/dev/null || true; rm -rf "$WORK"' EXIT

# Lay out the contents: the app, an Applications shortcut and a hidden background picture.
STAGE="$WORK/stage"
mkdir -p "$STAGE/.background"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
swift scripts/make-dmg-background.swift "$WORK"
tiffutil -cathidpicheck "$WORK/background.png" "$WORK/background@2x.png" \
  -out "$STAGE/.background/background.tiff" 2>/dev/null

# Make a writable image, open it, and let Finder arrange the window.
hdiutil detach -quiet "/Volumes/$VOLUME" 2>/dev/null || true
hdiutil create -quiet -volname "$VOLUME" -srcfolder "$STAGE" -fs HFS+ -format UDRW "$WORK/rw.dmg"
hdiutil attach -quiet -noautoopen "$WORK/rw.dmg"
osascript <<APPLESCRIPT
tell application "Finder"
  tell disk "$VOLUME"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set bounds of container window to {200, 120, 740, 508}
    set options to icon view options of container window
    set arrangement of options to not arranged
    set icon size of options to 112
    set text size of options to 13
    set background picture of options to file ".background:background.tiff"
    set position of item "Weightless.app" of container window to {140, 170}
    set position of item "Applications" of container window to {400, 170}
    update without registering applications
    delay 1
    close
  end tell
end tell
APPLESCRIPT
sync
hdiutil detach -quiet "/Volumes/$VOLUME"

# Compress into the final, read-only image.
rm -f "$DMG"
hdiutil convert -quiet "$WORK/rw.dmg" -format UDZO -imagekey zlib-level=9 -o "$DMG"
echo "Built $DMG"
