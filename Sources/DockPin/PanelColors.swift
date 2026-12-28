import SwiftUI

/// Snapshot both variants together when AppKit reports an accent change.
/// SwiftUI can then switch appearance without waiting for another notification.
struct SystemAccents {
    let light = PanelColors(.light)
    let dark = PanelColors(.dark)
}

struct PanelColors {
    let accent: Color
    let control: Color
    let onControl: Color
    let shade: Color
    let outline: Color
    let dark: Bool

    init(_ scheme: ColorScheme, accentColor: Color = Color(nsColor: .controlAccentColor)) {
        var environment = EnvironmentValues()
        environment.colorScheme = scheme
        let rgb = accentColor.resolve(in: environment)
        dark = scheme == .dark
        accent = Color(rgb)

        // Work in linear sRGB so scaling all channels scales relative luminance
        // by the same amount. Keep the system hue even for very bright accents.
        let r = Double(rgb.linearRed), g = Double(rgb.linearGreen), b = Double(rgb.linearBlue)
        let luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b
        func limited(to maximum: Double) -> Color {
            let scale = maximum / max(luminance, maximum)
            return Color(.sRGBLinear, red: r * scale, green: g * scale, blue: b * scale)
        }

        // White lettering on blue and purple, black on bright yellow, green, etc.
        // Cap the darker fills for at least 4.5:1 contrast with white text.
        let bright = luminance >= 0.25
        control = bright ? accent : limited(to: 0.18)
        onControl = bright ? .black : .white
        shade = bright ? .white : .black
        // Separate the thin outline from the map even with dark or pale accents.
        if dark && luminance < 0.30 {
            let amount = (0.30 - luminance) / (1 - luminance)
            func lighter(_ component: Double) -> Double { component + (1 - component) * amount }
            outline = Color(.sRGBLinear, red: lighter(r), green: lighter(g), blue: lighter(b))
        } else {
            outline = dark ? accent : limited(to: 0.24)
        }
    }
}
