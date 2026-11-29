#!/usr/bin/env bash
# Builds both icon files from the Icon Composer document Resources/AppIcon.icon:
#  - Resources/Assets.car, the live Liquid Glass icon macOS 26 shows.
#  - Resources/AppIcon.icns, the still version macOS 14 and 15 show, drawn by Icon Composer.
# Both are committed, because Xcode's asset tool doesn't run on build servers.
# Needs Xcode 26 or later. Usage: scripts/make-icon.sh
set -euo pipefail
cd "$(dirname "$0")/.."

ICTOOL="$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool"
[ -x "$ICTOOL" ] || { echo "Icon Composer not found. Install Xcode 26 or later." >&2; exit 1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
SET="$WORK/AppIcon.iconset"
mkdir -p "$SET"

"$ICTOOL" Resources/AppIcon.icon --export-image --output-file "$WORK/icon-1024.png" \
  --platform macOS --rendition Default --width 1024 --height 1024 --scale 1
# Icon Composer fills the canvas edge to edge. Classic macOS icons sit on Apple's grid,
# an 824-point tile centred on 1024, so shrink it and pad with transparent space.
sips -z 824 824 "$WORK/icon-1024.png" --out "$WORK/tile.png" >/dev/null
sips -p 1024 1024 "$WORK/tile.png" --out "$WORK/icon-1024.png" >/dev/null
for size in 16 32 128 256 512; do
  sips -z $size $size "$WORK/icon-1024.png" --out "$SET/icon_${size}x${size}.png" >/dev/null
  double=$((size * 2))
  sips -z $double $double "$WORK/icon-1024.png" --out "$SET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$SET" -o Resources/AppIcon.icns
echo "Built Resources/AppIcon.icns"

xcrun actool Resources/AppIcon.icon --compile "$WORK" \
  --platform macosx --target-device mac --minimum-deployment-target 14.0 \
  --app-icon AppIcon --output-partial-info-plist "$WORK/icon.plist" >/dev/null
cp "$WORK/Assets.car" Resources/Assets.car
echo "Built Resources/Assets.car"
