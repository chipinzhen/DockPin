import Foundation
import Testing
@testable import DockLogic

private let resources = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources")

@Test func everyLanguageHasAllMessagesAndPlaceholders() throws {
    let reference = UIStrings(.english, resources: resources)
    for language in AppLanguage.allCases where language != .system {
        let strings = UIStrings(language, resources: resources)
        let location = resources.appendingPathComponent(language.rawValue + ".lproj/Localizable.strings")
        let entries = try PropertyListDecoder().decode([String: String].self, from: Data(contentsOf: location))
        #expect(Set(entries.keys) == Set(Message.allCases.map(\.rawValue)))
        for key in Message.allCases {
            #expect(strings(key) == entries[key.rawValue])
            #expect(!strings(key).isEmpty)
            #expect(strings(key).components(separatedBy: "%@").count == reference(key).components(separatedBy: "%@").count)
        }
        #expect(strings(.current, "Test Display", strings.edge(.bottom)).contains("Test Display"))
    }
}

@Test func languageMenuKeepsNativeNamesAcrossLanguages() {
    let languages = AppLanguage.allCases.filter { $0 != .system }
    let names = languages.map { UIStrings($0, resources: resources)(.languageName) }
    #expect(Set(names).count == languages.count)
    for language in languages {
        let panel = UIStrings(language, resources: resources)
        #expect(AppLanguage.system.name(in: panel) == panel(.system))
        #expect(languages.map { $0.name(in: panel) } == names)
    }
}

@Test func languageSelectionOverridesSystem() {
    #expect(AppLanguage.system.resolve(preferences: ["zh-Hant-HK"]) == .traditional)
    #expect(AppLanguage.system.resolve(preferences: ["zh-Hans-CN"]) == .simplified)
    #expect(AppLanguage.system.resolve(preferences: ["ja-JP"]) == .japanese)
    #expect(AppLanguage.system.resolve(preferences: ["ko-KR"]) == .korean)
    #expect(AppLanguage.korean.resolve(preferences: ["en-US"]) == .korean)
    #expect(AppLanguage.system.resolve(preferences: ["en-HK"]) == .english)
    #expect(AppLanguage.english.resolve(preferences: ["ja-JP"]) == .english)
}

@Test func appDeclaresEveryLanguageAndLocalizesPermissionPrompts() throws {
    let data = try Data(contentsOf: resources.appendingPathComponent("Info.plist"))
    let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
    let info = try #require(plist as? [String: Any])
    let declared = try #require(info["CFBundleLocalizations"] as? [String])
    let languages = AppLanguage.allCases.filter { $0 != .system }.map(\.rawValue)
    #expect(Set(declared) == Set(languages))
    for language in languages {
        let url = resources.appendingPathComponent(language + ".lproj/InfoPlist.strings")
        let prompts = try PropertyListDecoder().decode([String: String].self, from: Data(contentsOf: url))
        for key in ["NSAccessibilityUsageDescription", "NSAppleEventsUsageDescription"] {
            let prompt = try #require(prompts[key])
            #expect(!prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }
}

@Test func languagePersistsSeparatelyFromDisplay() throws {
    let suite = "local.personal.DockPin.test." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set("saved-display", forKey: "pinnedDisplay")
    #expect(AppLanguage.load(from: defaults) == .system)
    for language in AppLanguage.allCases {
        language.save(to: defaults)
        let reloaded = try #require(UserDefaults(suiteName: suite))
        #expect(AppLanguage.load(from: reloaded) == language)
        #expect(reloaded.string(forKey: "pinnedDisplay") == "saved-display")
    }
}
