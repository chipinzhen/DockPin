import Foundation

public enum Message: String, CaseIterable, Sendable {
    case language, languageName, system, title, unlocked, paused, locked
    case pending, current, unknown, target, edge, left
    case bottom, right, primary, primaryName, selectDisplay, bottomOf
    case noneFound, managed, conflict, unlock, settings, checkForUpdates, quit
    case adjusting, moving, moveEdge, atEdge, grant, oneDisplay
    case openSettings, arrange, retry, pinned, restore, lock
    case switchTo, select, sides, returnBottom, disconnected, tapFailed
    case connect, spaces, blocked, permission, permissionUpdate, accessibility
    case control, option, push, gesture, automation, unconfirmed
    case interrupted, tooltip, targetTooltip
}

public enum AppLanguage: String, CaseIterable, Sendable {
    case system
    case english = "en"
    case simplified = "zh-Hans"
    case traditional = "zh-Hant"
    case japanese = "ja"
    case korean = "ko"

    public static let key = "interfaceLanguage"

    public static func load(from defaults: UserDefaults = .standard) -> Self {
        defaults.string(forKey: key).flatMap(Self.init(rawValue:)) ?? .system
    }

    public func save(to defaults: UserDefaults = .standard) {
        defaults.set(rawValue, forKey: Self.key)
    }

    public func resolve(preferences: [String]? = nil) -> Self {
        guard self == .system else { return self }
        let supported = Self.allCases.filter { $0 != .system }.map(\.rawValue)
        let best = Bundle.preferredLocalizations(from: supported, forPreferences: preferences).first
        return best.flatMap(Self.init(rawValue:)) ?? .english
    }

    public func name(in strings: UIStrings) -> String {
        if self == .system { return strings(.system) }
        // Show each language in its own writing system, regardless of the panel language.
        if self == strings.language { return strings(.languageName) }
        return UIStrings(self, resources: strings.resources)(.languageName)
    }
}

/// Select a single .lproj so the panel can change language without restarting
/// the application, rebuilding the event tap or changing macOS preferences.
public struct UIStrings {
    public let preference: AppLanguage
    public let language: AppLanguage
    fileprivate let resources: URL?
    private let bundle: Bundle

    public init(_ preference: AppLanguage, resources: URL? = Bundle.main.resourceURL) {
        self.preference = preference
        self.language = preference.resolve()
        self.resources = resources
        let folder = language.rawValue + ".lproj"
        let installed = resources.flatMap { Bundle(url: $0.appendingPathComponent(folder)) }
        #if DEBUG
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        bundle = installed ?? Bundle(url: root.appendingPathComponent("Resources/" + folder)) ?? .main
        #else
        bundle = installed ?? .main
        #endif
    }

    public func callAsFunction(_ key: Message, _ values: String...) -> String {
        let format = bundle.localizedString(forKey: key.rawValue, value: nil, table: nil)
        return values.isEmpty ? format : String(format: format, arguments: values)
    }

    public func edge(_ side: DockEdge) -> String {
        switch side {
        case .left: self(.left)
        case .bottom: self(.bottom)
        case .right: self(.right)
        }
    }
}
