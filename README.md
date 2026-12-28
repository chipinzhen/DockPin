# DockPin

Keep the macOS Dock at the bottom of the display you choose. DockPin runs in the menu bar and leaves your primary display, screen arrangement, and login items unchanged.

**[Download the latest DockPin release for Apple silicon](https://github.com/chipinzhen/DockPin/releases/latest)** · [All releases](https://github.com/chipinzhen/DockPin/releases)

## Requirements

- A Mac with Apple silicon running macOS 14 or later.
- At least two displays in extended mode to pin the Dock to a particular display.
- **Displays have separate Spaces** enabled under **System Settings > Desktop & Dock > Mission Control**. If you change this setting, log out and back in.

## Install

1. Download the `.dmg` file under **Assets**. To verify the download, save its matching `.sha256` file in the same folder and run `shasum -a 256 -c <checksum-filename>` with the actual checksum filename.
2. Open the DMG and drag **DockPin** to **Applications**. Eject the disk image.
3. Open **DockPin** from **Applications**. The app starts unlocked on first launch.

Starting with 1.4.1, official releases use a dedicated self-signed certificate. Apple has not notarized DockPin. If macOS cannot verify the developer, check the source of the download and review [Apple's guidance on opening apps safely](https://support.apple.com/en-us/102445). Stop if macOS reports malware or a damaged app.

## Check for updates

Starting with DockPin 1.4, open the menu bar window and click **Check for Updates…** at the bottom. Sparkle checks the signed feed on GitHub Releases and lets you review an available update before installing. DockPin does not schedule background checks or automatic installations. Users of 1.3 and earlier need to install the first update manually.

When upgrading from 1.4 or earlier, macOS may ask you to grant access again because the signing identity changed. Later releases reuse the same certificate so macOS can recognize the app across updates. Permission retention depends on macOS. If the lock stays active, leave your permissions as they are.

To test an unpublished build against a local feed, see [Release instructions](RELEASING.md).

## Pin the Dock

1. Pause any other app that manages the Dock. Select a screen in the preview or choose it from **Target display**. The outline and miniature Dock show your selection. The text above the preview shows the current position.
2. Select **Bottom**, then click **Open Permission Settings** if prompted. In **Privacy & Security**, enable DockPin under **Device Control and Data Access** or **Accessibility**, depending on your macOS version. If the app is missing, use the plus button to add it from **Applications**.
3. Click **Lock to This Display** and keep the pointer still for a moment. When the status reads **Locked**, you can close the window.

Click the DockPin menu bar icon on either display to bring the window to the front on that display. Clicking again keeps it open. Moving the window leaves the Dock on your selected display.

To switch displays, select another screen and click **Switch to This Display**. Click **Unlock** to clear the saved target. Hold **Option** to reach the bottom edge of another display temporarily, for example to use a Hot Corner.

Quitting DockPin stops the lock. On the next launch, DockPin tries to restore your selection. If a running app's name suggests a possible conflict, DockPin waits for you to start the lock manually.

### Placement and troubleshooting

| Situation | What to do |
| --- | --- |
| You want the Dock on the left or right | Choose **Left** or **Right** and confirm the change. macOS picks the outermost display and DockPin clears the bottom lock. Changing the edge through System Events may require **Automation** permission. You can also change it in [Desktop & Dock settings](https://support.apple.com/guide/mac-help/mchlp1119/mac). |
| Another display sits directly below the target | Offset the displays horizontally in System Settings so part of the target's bottom edge is exposed. |
| The Dock is missing or on the wrong display | Click **Move Back Here** or push the pointer against the target's bottom edge. Auto-hide, full-screen apps, and display changes can temporarily obscure the Dock's location. |
| You disconnected a display | DockPin pauses the lock and tries to restore it when the same display returns. |
| Permissions appear enabled after an update, but the lock is paused | Quit DockPin, remove its old entry from the relevant permission list, add the new copy from **Applications**, and reopen it. Local builds can have different signatures. |

Each Mac stores its own display selection and permissions.

## Appearance and language

DockPin follows the system appearance and accent color. The display preview, selection outline, edge controls, and main button update without restarting.

Use the **Language** menu beside the globe to choose **System Default**, English, Simplified Chinese, Traditional Chinese, Japanese, or Korean. The panel updates immediately and remembers your choice. macOS controls the language of system permission dialogs.

## How it works

DockPin remembers the target display by its system identifier. It compares each screen's frame with [NSScreen.visibleFrame](https://developer.apple.com/documentation/appkit/nsscreen/visibleframe) to estimate where the Dock is.

While locked, a [Core Graphics event tap](https://developer.apple.com/documentation/coregraphics/quartz-event-services) keeps the pointer out of the bottom two points of other displays where the Dock could appear. It preserves paths between stacked displays and ignores clicks, drags, scrolling, and keyboard events.

Moving the Dock briefly moves the pointer toward the selected edge. If the Dock drifts, DockPin waits for two matching observations and an idle pointer before trying one automatic correction. The lock works offline and never restarts the Dock, records pointer history, or captures the screen. The updater contacts GitHub when you request a check or download. You can revoke the device control permission in System Settings at any time.

## Build from source

Install the Apple Command Line Tools with Swift 6. Swift Package Manager fetches [Sparkle 2](https://sparkle-project.org/), and the build script embeds the framework and helpers in the app. From the repository root, run the tests and build the app.

```sh
swift test
./build.sh
open dist/DockPin.app
```

Quit any other copy of DockPin before launching the build. To inspect the display layout and Dock position without moving the pointer, run the diagnostic command.

```sh
dist/DockPin.app/Contents/MacOS/DockPin --diagnose
```

A process launched from Terminal may report different permissions from an app opened in Finder. Check the running app's status when troubleshooting.

### Create the disk image

Run `./package.sh` on the build Mac. On the first run, the script uses Python 3 to install `dmgbuild` in a virtual environment under `.build/`. The script builds an arm64 app in a temporary directory, signs it locally, and checks the mounted image, app signature, architecture, and language files. The default source build uses an ad hoc signature. See [Release instructions](RELEASING.md) for builds signed with the release certificate.

The DMG and SHA-256 checksum go into `dist/`. Packaging leaves the installed application and any existing `dist/DockPin.app` untouched. Macs that install the DMG do not need Python or developer tools.
