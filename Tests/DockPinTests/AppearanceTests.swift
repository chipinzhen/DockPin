import SwiftUI
import Combine
import Testing
import DockLogic
@testable import DockPin

private func luminance(_ color: Color) -> Double {
    let value = color.resolve(in: EnvironmentValues())
    return 0.2126 * Double(value.linearRed) + 0.7152 * Double(value.linearGreen) + 0.0722 * Double(value.linearBlue)
}

@Test func textAndOutlineAdaptToAccentBrightness() {
    for accent in [Color.black, .white, .yellow, .blue, .green, .purple, .orange, .gray] {
        for scheme in [ColorScheme.light, .dark] {
            let colors = PanelColors(scheme, accentColor: accent)
            let fill = luminance(colors.control), text = luminance(colors.onControl)
            #expect((max(text, fill) + 0.05) / (min(text, fill) + 0.05) >= 4.5)
            if scheme == .dark {
                #expect(luminance(colors.outline) >= 0.299)
            } else {
                #expect(luminance(colors.outline) <= 0.241)
            }
        }
    }
}

@Test @MainActor func systemColorChangeRefreshesOnlyAppearance() async throws {
    let display = Display(id: "test", name: "Display", bounds: .init(x: 0, y: 0, width: 800, height: 600))
    let desktop = Desktop(layout: DisplayLayout([display]), edge: .bottom, current: display.id,
                          separateSpaces: true, authorized: false, otherLock: false)
    let model = DockModel(desktop: desktop, saved: display.id)
    let language = model.strings.preference
    model.chooseEdge(.left)
    var refreshed = false
    let subscription = model.$accents.dropFirst().sink { _ in refreshed = true }
    defer { subscription.cancel() }
    NotificationCenter.default.post(name: NSColor.systemColorsDidChangeNotification, object: nil)
    for _ in 0..<100 where !refreshed { try await Task.sleep(for: .milliseconds(10)) }
    #expect(refreshed)
    #expect(model.edge == .left)
    #expect(model.target == display.id)
    #expect(model.selected == display.id)
    #expect(model.strings.preference == language)
}
