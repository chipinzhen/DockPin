import Combine
import Foundation
import Sparkle

@MainActor
final class UpdateChecker: ObservableObject {
    @Published private(set) var canCheck = false
    private let controller: SPUStandardUpdaterController?

    init() {
        // SwiftPM previews and tests run without the packaged app's Info.plist.
        guard Bundle.main.bundleURL.pathExtension == "app" else {
            controller = nil
            return
        }
        let updater = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil,
                                                   userDriverDelegate: nil)
        controller = updater
        updater.updater.publisher(for: \.canCheckForUpdates)
            .assign(to: &$canCheck)
    }

    func check() {
        guard canCheck else { return }
        controller?.checkForUpdates(nil)
    }
}
