import AppKit

// Finder places the app and the Applications link over this background.
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
for scale in [1, 2] {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 600 * scale, pixelsHigh: 352 * scale,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let graphics = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = graphics
    graphics.cgContext.scaleBy(x: CGFloat(scale), y: CGFloat(scale))

    func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> NSColor {
        NSColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: 1)
    }
    let ink = color(21, 41, 77), secondary = color(68, 88, 122)
    NSGradient(starting: color(233, 241, 255), ending: color(250, 252, 255))!
        .draw(in: NSRect(x: 0, y: 0, width: 600, height: 352), angle: 80)
    func title(_ label: String, at y: CGFloat, size: CGFloat, weight: NSFont.Weight, tint: NSColor) {
        let text = NSAttributedString(string: label, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: tint
        ])
        let bounds = text.size()
        text.draw(at: CGPoint(x: (600 - bounds.width) / 2, y: 352 - y - bounds.height / 2))
    }
    title("DockPin for Apple silicon", at: 46, size: 25, weight: .bold, tint: ink)
    title("Drag DockPin to the Applications folder.", at: 81, size: 15, weight: .regular, tint: secondary)
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: 264, y: 173))
    arrow.line(to: NSPoint(x: 334, y: 173))
    arrow.move(to: NSPoint(x: 318, y: 189))
    arrow.line(to: NSPoint(x: 334, y: 173))
    arrow.line(to: NSPoint(x: 318, y: 157))
    arrow.lineWidth = 5
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    color(41, 104, 229).setStroke()
    arrow.stroke()

    color(203, 217, 242).setFill()
    NSRect(x: 44, y: 62, width: 512, height: 1).fill()
    title("Eject this disk, then open DockPin from Applications.", at: 311, size: 13, weight: .medium, tint: ink)
    title("Use the Language menu to choose your preferred language.", at: 332, size: 12, weight: .regular, tint: secondary)
    NSGraphicsContext.restoreGraphicsState()
    let suffix = scale == 1 ? "" : "@2x"
    try bitmap.representation(using: .png, properties: [:])!
        .write(to: folder.appendingPathComponent("install\(suffix).png"))
}
