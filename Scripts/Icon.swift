import AppKit

// Draw the app icon directly at each of the system's native icon sizes.
func icon(_ pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = context
    let scale = CGFloat(pixels) / 1024
    context.cgContext.scaleBy(x: scale, y: scale)
    let tile = NSBezierPath(roundedRect: NSRect(x: 102, y: 103, width: 820, height: 820), xRadius: 189, yRadius: 189)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -15 * scale)
    shadow.shadowBlurRadius = 26 * scale
    shadow.shadowColor = .black.withAlphaComponent(0.32)
    shadow.set()
    NSColor.systemBlue.setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(colors: [NSColor(srgbRed: 0.19, green: 0.81, blue: 1, alpha: 1),
                        NSColor(srgbRed: 0.08, green: 0.40, blue: 0.97, alpha: 1),
                        NSColor(srgbRed: 0.25, green: 0.12, blue: 0.72, alpha: 1)])!.draw(in: tile, angle: -64)
    NSColor.white.withAlphaComponent(0.34).setStroke()
    tile.lineWidth = 6
    tile.stroke()

    let screen = NSBezierPath(roundedRect: CGRect(x: 199, y: 282, width: 626, height: 464), xRadius: 76, yRadius: 76)
    NSColor(srgbRed: 0.05, green: 0.09, blue: 0.41, alpha: 0.38).setFill()
    screen.fill()
    NSColor.white.setStroke()
    screen.lineWidth = 32
    screen.stroke()
    let shelf = NSBezierPath(roundedRect: CGRect(x: 292, y: 240, width: 440, height: 132), xRadius: 50, yRadius: 50)
    NSColor.white.setFill()
    shelf.fill()
    for (index, color) in [NSColor.systemBlue, .systemMint, .systemOrange, .systemPink].enumerated() {
        color.setFill()
        NSBezierPath(roundedRect: CGRect(x: 330 + index * 96, y: 268, width: 76, height: 76), xRadius: 19, yRadius: 19).fill()
    }
    let pin = NSBezierPath()
    pin.move(to: CGPoint(x: 512, y: 404))
    pin.curve(to: CGPoint(x: 398, y: 574), controlPoint1: CGPoint(x: 491, y: 430), controlPoint2: CGPoint(x: 398, y: 503))
    pin.appendArc(withCenter: CGPoint(x: 512, y: 574), radius: 114, startAngle: 180, endAngle: 0, clockwise: true)
    pin.curve(to: CGPoint(x: 512, y: 404), controlPoint1: CGPoint(x: 626, y: 503), controlPoint2: CGPoint(x: 533, y: 430))
    pin.close()
    pin.appendOval(in: CGRect(x: 464, y: 526, width: 96, height: 96))
    pin.windingRule = .evenOdd
    NSColor.white.setFill()
    pin.fill()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let directory = URL(fileURLWithPath: CommandLine.arguments[1])
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let suffix = scale == 2 ? "@2x" : ""
        try icon(size * scale).write(to: directory.appendingPathComponent("icon_\(size)x\(size)\(suffix).png"))
    }
}
