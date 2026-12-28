#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
triple="arm64-apple-macosx14.0"
swift build --product DockPin --triple "$triple" -c release
bin="$(swift build --triple "$triple" -c release --show-bin-path)"
app="${1:-$PWD/dist}/DockPin.app"
sparkle="$PWD/.build/artifacts/sparkle/Sparkle"
test "$(/usr/bin/lipo -archs "$bin/DockPin")" = arm64
icons="$PWD/.build/DockPin.iconset"
mkdir -p "$icons" "$app/Contents/MacOS" "$app/Contents/Resources"
swift Scripts/Icon.swift "$icons"
iconutil -c icns "$icons" -o "$app/Contents/Resources/DockPin.icns"
plutil -lint Resources/Info.plist Resources/*.lproj/*.strings
cp -R Resources/*.lproj "$app/Contents/Resources/"
cp Resources/Info.plist "$app/Contents/Info.plist"
install -m 755 "$bin/DockPin" "$app/Contents/MacOS/DockPin"

# Ship the framework and all its helpers with the app, without Intel slices.
framework="$app/Contents/Frameworks/Sparkle.framework"
mkdir -p "$app/Contents/Frameworks"
ditto "$sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework" "$framework"
cp "$sparkle/LICENSE" "$app/Contents/Resources/Sparkle-LICENSE.txt"
while IFS= read -r -d '' file; do
    if file -b "$file" | grep -q 'Mach-O'; then
        if [[ "$(/usr/bin/lipo -archs "$file")" != arm64 ]]; then
            /usr/bin/lipo "$file" -thin arm64 -output "$file"
        fi
        test "$(/usr/bin/lipo -archs "$file")" = arm64
    fi
done < <(find "$framework" -type f -perm -100 -print0)

# Remove local SwiftPM build directories from the distributed runpaths.
exe="$app/Contents/MacOS/DockPin"
while IFS= read -r rpath; do
    case "$rpath" in
        /usr/lib/swift|@executable_path/../Frameworks) ;;
        *) /usr/bin/install_name_tool -delete_rpath "$rpath" "$exe" ;;
    esac
done < <(/usr/bin/otool -l "$exe" | awk '/cmd LC_RPATH/ {getline; getline; sub(/^ *path /,""); sub(/ \(offset [0-9]+\)$/,""); print}')
codesign --force --sign - --timestamp=none "$app"
codesign --verify --deep --strict "$app"
echo "Built DockPin at $app"
