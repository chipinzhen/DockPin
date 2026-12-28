#!/bin/bash
# Sign only the requested release, even when dist/ contains older builds.
set -euo pipefail
cd "$(dirname "$0")/.."
key="${SPARKLE_PRIVATE_KEY:-}"
unset SPARKLE_PRIVATE_KEY
if [[ "${GITHUB_ACTIONS:-}" == true && -z "$key" ]]; then
    echo "Missing Actions secret SPARKLE_PRIVATE_KEY." >&2
    exit 1
fi
tools="$PWD/.build/artifacts/sparkle/Sparkle/bin"
info=Resources/Info.plist
version="$(plutil -extract CFBundleShortVersionString raw -o - "$info")"
build="$(plutil -extract CFBundleVersion raw -o - "$info")"
identifier="$(plutil -extract CFBundleIdentifier raw -o - "$info")"
feed="$(plutil -extract SUFeedURL raw -o - "$info")"
test "$feed" = "https://github.com/chipinzhen/DockPin/releases/latest/download/appcast.xml"
prefix="${feed%/latest/download/appcast.xml}/download/v$version/"
name="DockPin-$version-AppleSilicon"
(cd dist && shasum -a 256 -c "$name.dmg.sha256")
stage="$(mktemp -d "$PWD/.build/appcast.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
cp "dist/$name.dmg" "$stage/"
cp "ReleaseNotes/$version.txt" "$stage/$name.txt"

# Use the dedicated Keychain entry locally. On Actions, read the key via
# stdin so it never appears in process arguments or a file on the runner.
sparkle_tool() {
    local tool="$1"
    shift
    if [[ -n "$key" ]]; then
        printf '%s\n' "$key" | "$tools/$tool" --ed-key-file - "$@"
    else
        "$tools/$tool" --account "$identifier" "$@"
    fi
}
sparkle_tool generate_appcast --download-url-prefix "$prefix" --maximum-deltas 0 \
    --embed-release-notes "$stage"
appcast="$stage/appcast.xml"
read_field() { /usr/bin/xmllint --nonet --xpath "string($1)" "$appcast"; }
item=/rss/channel/item
test "$(read_field '/rss/channel/*[local-name()="bundleIdentifier"]')" = "$identifier"
test "$(read_field "$item/*[local-name()='version']")" = "$build"
test "$(read_field "$item/*[local-name()='shortVersionString']")" = "$version"
test "$(read_field "$item/enclosure/@url")" = "$prefix$name.dmg"
test "$(read_field "$item/enclosure/@length")" = "$(stat -f %z "dist/$name.dmg")"
sig="$(read_field "$item/enclosure/@*[local-name()='edSignature']")"
if [[ -z "$sig" ]]; then
    echo "Missing DMG signature. Check that the signing key matches SUPublicEDKey." >&2
    exit 1
fi
sparkle_tool sign_update --verify "$appcast"
sparkle_tool sign_update --verify "dist/$name.dmg" "$sig"
mv "$appcast" dist/appcast.xml
echo "Verified the signed feed and $name.dmg (build $build)."
