import SwiftUI
import DockLogic

struct DisplayMap: View {
    @ObservedObject var model: DockModel
    let colors: PanelColors

    var body: some View {
        GeometryReader { canvas in
            let layout = model.desktop.layout
            ForEach(Array(layout.displays.enumerated()), id: \.element.id) { index, display in
                let rect = layout.previewFrame(display, in: canvas.size)
                let selected = model.previewID == display.id
                Button {
                    model.select(display.id)
                } label: {
                    MiniDisplay(colors: colors, screen: display, number: index + 1, selected: selected,
                                edge: model.edge, size: rect.size, primaryLabel: model.strings(.primary))
                }
                .buttonStyle(.plain)
                .disabled(model.busy)
                .accessibilityLabel(model.strings(.selectDisplay, display.isPrimary ? model.strings(.primaryName, display.name) : display.name))
                .accessibilityAddTraits(selected ? .isSelected : [])
                .help(model.strings(.bottomOf, display.name))
                .position(x: rect.midX, y: rect.midY)
            }
        }
        .padding(14)
        .frame(height: 172)
        .background {
            ZStack {
                Color.primary.opacity(colors.dark ? 0.055 : 0.035)
                colors.accent.opacity(colors.dark ? 0.065 : 0.04)
                Canvas { context, size in
                    for x in stride(from: 6.0, to: size.width, by: 12) {
                        for y in stride(from: 6.0, to: size.height, by: 12) {
                            let dot = CGRect(x: x, y: y, width: 1.4, height: 1.4)
                            context.fill(Path(ellipseIn: dot), with: .color(.primary.opacity(0.11)))
                        }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }
    }
}

private struct MiniDisplay: View {
    let colors: PanelColors
    let screen: Display
    let number: Int
    let selected: Bool
    let edge: DockEdge
    let size: CGSize
    let primaryLabel: String

    private var compact: Bool { size.width < 104 || size.height < 70 }
    private var corner: CGFloat { min(9, size.height * 0.1) }

    var body: some View {
        ZStack {
            Wallpaper(colors: colors, active: selected)
            if !compact {
                VStack(spacing: 3) {
                    Text(screen.name)
                        .font(.system(size: 15, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if screen.isPrimary {
                        Text(primaryLabel)
                            .font(.system(size: 10, weight: .medium))
                            .opacity(0.9)
                    }
                }
                .padding(.horizontal, 20)
                .offset(y: -2)
            } else {
                Text("\(number)").font(.callout.bold())
            }
            if selected {
                if !compact {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 14))
                        .symbolRenderingMode(.palette).foregroundStyle(colors.control, colors.onControl)
                        .frame(maxWidth: .infinity, maxHeight: .infinity,
                               alignment: edge == .right ? .topLeading : .topTrailing)
                        .padding(6)
                }
                let bottom = edge == .bottom
                let unit = min(8.5, (bottom ? size.width : size.height) / 11)
                MiniDock(unit: unit, accent: colors.accent)
                    .rotationEffect(.degrees(bottom ? 0 : 90))
                    .position(x: bottom ? size.width / 2 : edge == .left ? unit * 1.4 : size.width - unit * 1.4,
                              y: bottom ? size.height - unit * 1.4 : size.height / 2)
            }
        }
        .foregroundStyle(selected ? colors.onControl : Color.primary)
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: corner))
        .overlay {
            if selected {
                RoundedRectangle(cornerRadius: corner + 3)
                    .inset(by: -3).stroke(colors.outline, lineWidth: 2.2)
            }
        }
        .contentShape(Rectangle())
        .shadow(color: .black.opacity(selected ? 0.14 : 0.08), radius: 4, y: 2)
    }
}

private struct MiniDock: View {
    let unit: CGFloat
    let accent: Color
    private var colors: [Color] { [accent, .green, .white, .orange, .pink, .indigo, .mint] }
    var body: some View {
        HStack(spacing: unit * 0.25) {
            ForEach(colors.indices, id: \.self) { i in
                RoundedRectangle(cornerRadius: unit * 0.27)
                    .fill(colors[i].gradient)
                    .frame(width: unit, height: unit)
            }
        }
        .padding(unit * 0.29)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.65),
                    in: RoundedRectangle(cornerRadius: unit * 0.56))
        .fixedSize()
    }
}

private struct Wallpaper: View {
    let colors: PanelColors
    let active: Bool
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let surface = Path(CGRect(origin: .zero, size: size))
            let base = active ? colors.control : Color(nsColor: .windowBackgroundColor)
            context.fill(surface, with: .color(base))
            let tint = active ? colors.shade : colors.accent
            context.fill(surface, with: .linearGradient(
                Gradient(colors: [tint.opacity(colors.dark ? 0.4 : 0.28), tint.opacity(0.07)]),
                startPoint: .zero, endPoint: CGPoint(x: w, y: h)))
            let waves: [Color] = active
                ? [colors.shade.opacity(0.42), colors.accent, .white.opacity(0.44)]
                : [.primary.opacity(0.12), colors.accent.opacity(0.25), .white.opacity(0.18)]
            for i in 0..<3 {
                let v = CGFloat(i) * 0.145
                var wave = Path()
                wave.move(to: CGPoint(x: 0, y: h * (0.64 + v)))
                wave.addCurve(to: CGPoint(x: w, y: h * (0.05 + v)),
                              control1: CGPoint(x: w * 0.56, y: h * (1.18 - v)),
                              control2: CGPoint(x: w * 0.55, y: h * (0.18 + v)))
                wave.addLine(to: CGPoint(x: w, y: h))
                wave.addLine(to: CGPoint(x: 0, y: h))
                wave.closeSubpath()
                context.fill(wave, with: .linearGradient(
                    Gradient(colors: [waves[i], .clear]),
                    startPoint: CGPoint(x: w, y: 0), endPoint: CGPoint(x: w * 0.18, y: h)))
            }
        }
    }
}
