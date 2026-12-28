import AppKit
import Sparkle

// A disposable host for the packaged Sparkle framework. This only requests
// update information. It never downloads an archive or starts an installer.
@MainActor final class FeedProbe: NSObject, SPUUpdaterDelegate {
    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        print("available \(item.versionString)")
        exit(0)
    }

    func updaterDidNotFindUpdate(_ updater: SPUUpdater, error: Error) {
        print("current")
        exit(0)
    }

    func updater(_ updater: SPUUpdater, didAbortWithError error: Error) {
        let outer = error as NSError
        let inner = outer.userInfo[NSUnderlyingErrorKey] as? NSError
        // SUAppcastParseError with an underlying SUValidationError.
        if outer.code == 1000 && inner?.code == 3002 {
            print("invalid signature")
            exit(0)
        }
        print(outer)
        exit(1)
    }
}

NSApplication.shared.setActivationPolicy(.prohibited)
let probe = FeedProbe()
let controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: probe,
                                              userDriverDelegate: nil)
try controller.updater.start()
precondition(controller.updater.canCheckForUpdates)
precondition(!controller.updater.automaticallyChecksForUpdates)
controller.updater.checkForUpdateInformation()
RunLoop.main.run(until: Date().addingTimeInterval(12))
exit(2)
