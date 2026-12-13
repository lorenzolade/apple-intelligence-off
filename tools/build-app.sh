#!/bin/bash
# Builds .build/AIOff.app from source. Needs only the Xcode Command Line Tools
# (xcode-select --install). The app is ad-hoc signed on your Mac: no Apple
# developer certificate, nothing downloaded.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
bin="$(swift build -c release --show-bin-path)/aioff"

app=".build/AIOff.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin" "$app/Contents/MacOS/AIOff"
cp LICENSE THIRD-PARTY-NOTICES.md "$app/Contents/Resources/"

cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>AIOff</string>
  <key>CFBundleIdentifier</key><string>io.github.lorenzolade.aioff.app</string>
  <key>CFBundleName</key><string>AIOff</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>15.1</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "Built $app"
