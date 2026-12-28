import AppKit
import ApplicationServices
import DockLogic

struct Desktop: Equatable {
    let layout: DisplayLayout
    let edge: DockEdge
    let current: String?
    let separateSpaces: Bool
    let authorized: Bool
    let otherLock: Bool

    // Treat explicit Dock positioning terms as a possible conflict. Match
    // whole words, including CamelCase, so unrelated utilities stay usable.
    static func mayControlDock(_ name: String) -> Bool {
        guard name.localizedCaseInsensitiveContains("dock") else { return false }
        var words = ""
        for character in name {
            if character.isUppercase, words.last?.isLowercase == true { words.append(" ") }
            words.append(character)
        }
        let terms = Set(words.lowercased().split { !$0.isLetter })
        return terms.contains("dock") && !terms.isDisjoint(with: ["pin", "lock", "anchor"])
    }

    @MainActor private static var hasOtherController: Bool {
        let current = NSRunningApplication.current
        return NSWorkspace.shared.runningApplications.contains { app in
            guard app != current, app.activationPolicy != .prohibited,
                  let name = app.localizedName else { return false }
            return mayControlDock(name)
        }
    }

    @MainActor static func read() -> Self {
        let prefs = UserDefaults.standard.persistentDomain(forName: "com.apple.dock")
        let edge = (prefs?["orientation"] as? String).flatMap(DockEdge.init(rawValue:)) ?? .bottom
        var displays: [Display] = []
        var candidates: [String] = []
        for screen in NSScreen.screens {
            guard let number = screen.deviceDescription[.init("NSScreenNumber")] as? CGDirectDisplayID else { continue }
            let uuid = CGDisplayCreateUUIDFromDisplayID(number)?.takeRetainedValue()
            let stableID = uuid.map { CFUUIDCreateString(nil, $0) as String } ?? "display-\(number)"
            let id = displays.contains(where: { $0.id == stableID }) ? "\(stableID)-\(number)" : stableID
            let display = Display(id: id, name: screen.localizedName,
                                  bounds: CGDisplayBounds(number), isPrimary: CGDisplayIsMain(number) != 0)
            displays.append(display)
            // AppKit y coordinates increase upwards. Ignore the top menu bar.
            let full = screen.frame, visible = screen.visibleFrame
            let gap: CGFloat = switch edge {
            case .bottom: visible.minY - full.minY
            case .left: visible.minX - full.minX
            case .right: full.maxX - visible.maxX
            }
            if gap > 0.5 { candidates.append(id) }
        }
        displays.sort { ($0.bounds.midX, $0.bounds.midY) < ($1.bounds.midX, $1.bounds.midY) }
        return Self(layout: DisplayLayout(displays), edge: edge,
                    current: candidates.count == 1 ? candidates.first : nil,
                    separateSpaces: NSScreen.screensHaveSeparateSpaces,
                    authorized: AXIsProcessTrusted(),
                    otherLock: hasOtherController)
    }

    static func permissionName(in strings: UIStrings) -> String {
        if #available(macOS 27.3, *) { return "System & App Protection Override" }
        let key: Message
        if #available(macOS 27, *) { key = .control } else { key = .accessibility }
        // Show the Settings label as well when the system uses another language.
        let system = UIStrings(.system)
        if strings.language != system.language {
            return strings(key) + " (" + system(key) + ")"
        }
        return strings(key)
    }

    @MainActor static func requestAccess() {
        // The SDK declares kAXTrustedCheckOptionPrompt as mutable, which
        // prevents importing that global directly in Swift 6 strict mode.
        let options = ["AXTrustedCheckOptionPrompt": true]
        _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
        openSettings("com.apple.preference.security?Privacy_Accessibility")
    }

    @MainActor static func openSettings(_ pane: String = "com.apple.Desktop-Settings.extension") {
        guard let url = URL(string: "x-apple.systempreferences:\(pane)") else { return }
        NSWorkspace.shared.open(url)
    }

    static func script(for edge: DockEdge) -> String {
        "tell application \"System Events\" to set screen edge of dock preferences to \(edge.rawValue)"
    }

    /// Called only for an explicit change of edge. No Dock restart or defaults writes.
    @MainActor static func changeEdge(to edge: DockEdge) -> Bool {
        guard let script = NSAppleScript(source: script(for: edge)) else { return false }
        var error: NSDictionary?
        script.executeAndReturnError(&error)
        return error == nil
    }
}
