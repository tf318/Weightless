#!/usr/bin/env bash
# Builds a release .app bundle into dist/. Usage: scripts/build-app.sh [version]
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="Weightless"
BUNDLE_ID="io.github.tf318.weightless"
VERSION="${1:-0.1.0}"
# The build number counts commits, so each build has its own, shown in About as "0.1.0 (38)".
BUILD="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
APP="dist/${APP_NAME}.app"

swift build -c release --arch arm64
BIN="$(swift build -c release --arch arm64 --show-bin-path)/${APP_NAME}"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/${APP_NAME}"
# Classic icon for macOS 14 and 15 (built by scripts/make-icon.sh).
cp Resources/AppIcon.icns "$APP/Contents/Resources/"

# Live Liquid Glass icon for macOS 26, compiled from the Icon Composer document.
ICON_NAME_KEY=""
if xcrun actool --version >/dev/null 2>&1; then
  xcrun actool Resources/AppIcon.icon --compile "$APP/Contents/Resources" \
    --platform macosx --target-device mac --minimum-deployment-target 14.0 \
    --app-icon AppIcon --output-partial-info-plist "$(mktemp -d)/icon.plist" >/dev/null
  ICON_NAME_KEY="<key>CFBundleIconName</key><string>AppIcon</string>"
else
  echo "Note: actool isn't ready, so the app gets only the classic icon. Run: xcodebuild -runFirstLaunch" >&2
fi

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>${APP_NAME}</string>
  <key>CFBundleDisplayName</key><string>${APP_NAME}</string>
  <key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
  <key>CFBundleExecutable</key><string>${APP_NAME}</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  ${ICON_NAME_KEY}
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${BUILD}</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key><string>© 2026 Weightless contributors</string>
</dict>
</plist>
PLIST

# Ad-hoc signature: required to run on Apple Silicon; no developer account needed.
codesign --force --deep --sign - "$APP"
echo "Built $APP"
