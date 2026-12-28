#!/bin/bash
# Build in a separate directory. Never change a DockPin.app already in use.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build dist
tools="$PWD/.build/dmg-venv"
if [[ ! -x "$tools/bin/dmgbuild" ]]; then
    python3 -m venv "$tools"
    "$tools/bin/python" -m pip install 'dmgbuild==2.0.0'
fi

stage="$(mktemp -d "$PWD/.build/package.XXXXXX")"
mount="$stage/verify"
cleanup() {
    if [[ -d "$mount/DockPin.app" ]]; then
        hdiutil detach "$mount" -quiet || return 1
    fi
    rm -rf "$stage"
}
trap cleanup EXIT
app="$stage/DockPin.app"
exe="Contents/MacOS/DockPin"
version="$(plutil -extract CFBundleShortVersionString raw -o - Resources/Info.plist)"
name="DockPin-$version-AppleSilicon.dmg"
mkdir -p "$mount"
./build.sh "$stage"
swift Scripts/InstallerArt.swift "$stage"
"$tools/bin/dmgbuild" -s Scripts/dmg-settings.py -D "stage=$stage" "DockPin" "$stage/$name"
hdiutil verify "$stage/$name" -quiet
hdiutil attach -nobrowse -readonly -mountpoint "$mount" -quiet "$stage/$name"
test "$(readlink "$mount/Applications")" = "/Applications"
test -f "$mount/.DS_Store"
codesign --verify --deep --strict --all-architectures "$mount/DockPin.app"
test "$(/usr/bin/lipo -archs "$mount/DockPin.app/$exe")" = arm64
test -x "$mount/DockPin.app/Contents/Frameworks/Sparkle.framework/Autoupdate"
test -f "$mount/DockPin.app/Contents/Resources/Sparkle-LICENSE.txt"
for directory in Resources/*.lproj; do
    for file in Localizable.strings InfoPlist.strings; do
        cmp "$directory/$file" "$mount/DockPin.app/Contents/$directory/$file"
    done
done
cmp "$app/$exe" "$mount/DockPin.app/$exe"
hdiutil detach "$mount" -quiet
mv "$stage/$name" "dist/$name"
(cd dist && shasum -a 256 "$name" > "$name.sha256")
echo "Created and verified $PWD/dist/$name"
