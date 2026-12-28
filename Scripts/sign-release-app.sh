#!/bin/bash
# Sign the staged app or check a release copy, including one on a mounted DMG.
set -euo pipefail
verify=false
if [[ "${1:-}" == --verify ]]; then
    verify=true
    shift
fi
if [[ $# != 1 || ! -f "$1/Contents/MacOS/DockPin" ]]; then
    echo "Usage: $0 [--verify] /path/to/DockPin.app" >&2
    exit 1
fi
app="$1"
cmp "$(dirname "$0")/../Resources/Info.plist" "$app/Contents/Info.plist"
if [[ "$verify" == false && "${GITHUB_ACTIONS:-}" == true ]]; then
    if [[ -z "${DOCKPIN_SIGNING_P12:-}" || -z "${DOCKPIN_SIGNING_PASSWORD:-}" ]]; then
        echo "Missing DockPin signing certificate or password." >&2
        exit 1
    fi
fi

# These are public certificate fingerprints. codesign selects identities by SHA-1.
identity=74f44bf4a9524db07ead7e2ecea556dacb500ace
sha256=53b421869e846d99294e2410dfdfd0e22cd2cbae57232d3b085916667a708b5f
requirement="identifier \"local.personal.DockPin\" and certificate leaf = H\"$identity\""
umask 077
work="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/dockpin-sign.XXXXXXXX")"
keychain="$work/release.keychain-db"
cleanup() {
    if [[ -f "$keychain" ]]; then
        /usr/bin/security delete-keychain "$keychain"
    fi
    rm -rf "$work"
}
trap cleanup EXIT

if [[ "$verify" == false ]]; then
    if [[ "${GITHUB_ACTIONS:-}" == true ]]; then
        p12="$DOCKPIN_SIGNING_P12"
        password="$DOCKPIN_SIGNING_PASSWORD"
        unset DOCKPIN_SIGNING_P12 DOCKPIN_SIGNING_PASSWORD
        printf '%s' "$p12" | /usr/bin/base64 -D > "$work/release.p12"
        unset p12
        lock="$(/usr/bin/openssl rand -hex 32)"
        echo "Preparing a temporary signing keychain."
        search=()
        while IFS= read -r path; do
            search+=("$path")
        done < <(/usr/bin/security list-keychains -d user | sed -n 's/^ *"\(.*\)" *$/\1/p')
        /usr/bin/security create-keychain -p "$lock" "$keychain"
        /usr/bin/security set-keychain-settings -lut 900 "$keychain"
        /usr/bin/security unlock-keychain -p "$lock" "$keychain"
        # Keep the login keychain available and make this identity discoverable
        # to both codesign and the keychain services it uses on hosted runners.
        /usr/bin/security list-keychains -d user -s "$keychain" "${search[@]}"
        echo "Importing the encrypted release identity."
        /usr/bin/security import "$work/release.p12" -f pkcs12 -k "$keychain" \
            -P "$password" -T /usr/bin/codesign
        unset password
        if ! /usr/bin/security find-identity -p codesigning "$keychain" | grep -iF "$identity" >/dev/null; then
            echo "The release identity was not imported into the temporary keychain." >&2
            exit 1
        fi
        echo "Configuring codesign access to the imported key."
        /usr/bin/security set-key-partition-list -S apple-tool:,apple: \
            -k "$lock" "$keychain" >/dev/null
        unset lock
    fi
    echo "Signing the DockPin app."
    /usr/bin/codesign --force --sign "$identity" --timestamp=none "$app"
fi

/usr/bin/codesign --verify --deep --strict --all-architectures -R "=$requirement" "$app"
/usr/bin/codesign -d --extract-certificates="$work/cert" "$app"
if [[ "$(shasum -a 256 "$work/cert0" | awk '{print $1}')" != "$sha256" ]]; then
    echo "Unexpected DockPin signing certificate." >&2
    exit 1
fi
echo "Verified DockPin's release signing identity."
