#!/bin/zsh
# Builds Armoire as a universal (Apple silicon + Intel) app.
# Usage: ./build.sh                    installs to ~/Applications/Armoire.app
#        OUT_DIR=dist ./build.sh       builds into dist/ instead (for releases)
#        APP_NAME=Foo ./build.sh       same app under another name
set -e
cd "$(dirname "$0")"
APP_NAME="${APP_NAME:-Armoire}"
OUT_DIR="${OUT_DIR:-$HOME/Applications}"
APP="$OUT_DIR/$APP_NAME.app"
mkdir -p "$OUT_DIR"
[[ "$OUT_DIR" == "$HOME/Applications" ]] && { osascript -e "tell application id \"local.claude-apps-launcher\" to quit" 2>/dev/null || true; }
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
TMP="$(mktemp -d)"
for arch in arm64 x86_64; do
  swiftc -O -target "$arch-apple-macos13.0" main.swift MenuRow.swift Catalog.swift -o "$TMP/launcher-$arch" -framework AppKit -framework ServiceManagement -framework WebKit
done
lipo -create "$TMP/launcher-arm64" "$TMP/launcher-x86_64" -output "$APP/Contents/MacOS/launcher"
rm -rf "$TMP"
ICONSET="${TMPDIR:-/tmp}/armoire.iconset"
rm -rf "$ICONSET"
swift make-icon.swift "$ICONSET" icon-preview.png
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/launcher-icon.icns"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>local.claude-apps-launcher</string>
  <key>CFBundleName</key><string>$APP_NAME</string>
  <key>CFBundleDisplayName</key><string>$APP_NAME</string>
  <key>CFBundleExecutable</key><string>launcher</string>
  <key>CFBundleIconFile</key><string>launcher-icon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.1.0</string>
  <key>CFBundleVersion</key><string>2</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
if [[ "$OUT_DIR" == "$HOME/Applications" ]]; then
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP"
  touch "$APP"
fi
echo "Built $APP"
