#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
triple="arm64-apple-macosx14.0"
swift build --product DockPin --triple "$triple" -c release
bin="$(swift build --triple "$triple" -c release --show-bin-path)"
app="${1:-$PWD/dist}/DockPin.app"
test "$(/usr/bin/lipo -archs "$bin/DockPin")" = arm64
icons="$PWD/.build/DockPin.iconset"
mkdir -p "$icons" "$app/Contents/MacOS" "$app/Contents/Resources"
swift Scripts/Icon.swift "$icons"
iconutil -c icns "$icons" -o "$app/Contents/Resources/DockPin.icns"
plutil -lint Resources/Info.plist Resources/*.lproj/*.strings
cp -R Resources/*.lproj "$app/Contents/Resources/"
cp Resources/Info.plist "$app/Contents/Info.plist"
install -m 755 "$bin/DockPin" "$app/Contents/MacOS/DockPin"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict "$app"
echo "Built DockPin at $app"
