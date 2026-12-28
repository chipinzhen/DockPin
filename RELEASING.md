# Release DockPin

DockPin checks the [latest stable release feed](https://github.com/chipinzhen/DockPin/releases/latest/download/appcast.xml) when a user clicks **Check for Updates…**. The signed feed points to the matching versioned DMG on GitHub Releases. Each stable release must include its own `appcast.xml`. Keep prereleases separate from Latest.

## Signing setup

The app embeds a public verification key in `SUPublicEDKey` in `Resources/Info.plist`. The matching Sparkle private key belongs in the macOS login Keychain under account `local.personal.DockPin` and in the GitHub Actions **repository secret** `SPARKLE_PRIVATE_KEY`. Keep an encrypted backup of the original key outside the repository. Never put the private key in a commit, release asset, workflow file, console log, or issue.

To check the public key on the signing Mac, run the following from the repository root. Both commands must print the same public value.

```sh
swift package resolve
.build/artifacts/sparkle/Sparkle/bin/generate_keys --account local.personal.DockPin -p
plutil -extract SUPublicEDKey raw Resources/Info.plist
```

Check the secret name under **Settings → Secrets and variables → Actions → Repository secrets**. Keep write access limited to trusted maintainers. Review changes to workflows and build scripts before tagging. Restrict who can push release tags. A workflow with access to the private key can sign updates.

Sparkle signs the feed and the DMG. Starting with 1.4.1, DockPin also uses a dedicated self-signed macOS identity. Keep the bundle identifier and certificate stable across releases. A self-signed certificate does not establish Apple Developer ID trust or guarantee that macOS will retain permissions.

The Actions repository secrets `DOCKPIN_SIGNING_P12` and `DOCKPIN_SIGNING_PASSWORD` hold the base64-encoded, password-protected PKCS#12 identity and its password. Export only the DockPin identity. The signing step imports it into a temporary keychain and deletes the keychain before packaging. The workflow checks the certificate against the public fingerprints in `Scripts/sign-release-app.sh` before and after creating the DMG. Missing credentials or a different identity stop the release. No changes to system trust are required.

## Local checks

On the signing Mac, with the release identity and Sparkle key in the login keychain, run these commands without publishing or installing anything.

```sh
swift test
stage="$(mktemp -d)"
./build.sh "$stage"
./Scripts/sign-release-app.sh "$stage/DockPin.app"
./package.sh --signed-app "$stage/DockPin.app"
./Scripts/sign-update.sh
python3 Scripts/test-updates.py
```

The Sparkle signing script uses the dedicated Keychain account locally. It stages one DMG and its plain-text release notes, generates the signed appcast, and verifies both signatures. The test runs the bundled Sparkle framework in a temporary host against a loopback server. It checks an older build, the current build, and a modified feed. It never installs an update.

## Publish a stable release

1. In `Resources/Info.plist`, set `CFBundleShortVersionString` to the release number and increase the integer `CFBundleVersion`. Sparkle compares build numbers. The first updater build is 1.4, build 6.
2. Add `ReleaseNotes/<version>.txt` in English. Run the local checks, review the diff, and merge the release commit into `main`.
3. Run [Release DockPin](.github/workflows/release.yml) from the Actions page on `main` to validate the release on a hosted runner. A manual run checks the build, signing, and feed without publishing.
4. Tag the validated commit and push the tag when ready to publish. For the first release, the tag is `v1.4`.
5. The workflow checks the tag and build number, runs tests on Apple silicon, builds the DMG, signs and tests the feed, then publishes the DMG, SHA-256 file, and signed appcast together. Check that the new release is marked **Latest**.
6. Download the public assets and verify their checksum. Test **Check for Updates…** from a copy of the previous updater-enabled release. Users on 1.3 and earlier must install 1.4 or later manually once.

If a published build needs a correction, publish a new version with a higher build number. Do not edit a signed feed or replace a signed DMG in place.

See [Sparkle publishing](https://sparkle-project.org/documentation/publishing/), [Sparkle configuration](https://sparkle-project.org/documentation/customization/), and [GitHub Actions secrets](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets).
