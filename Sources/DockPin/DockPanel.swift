import SwiftUI
import DockLogic

struct DockPanel: View {
    @ObservedObject var model: DockModel
    @ObservedObject var updates: UpdateChecker
    @Environment(\.colorScheme) private var scheme

    private var colors: PanelColors { scheme == .dark ? model.accents.dark : model.accents.light }
    private var strings: UIStrings { model.strings }

    private var status: String {
        if model.state == .off { return strings(.unlocked) }
        if model.state != .running { return strings(.paused) }
        return strings(model.desktop.current == model.target ? .locked : .pending)
    }

    private var currentPosition: String {
        let desktop = model.desktop
        if let screen = desktop.layout.display(desktop.current) {
            return strings(.current, screen.name, strings.edge(desktop.edge))
        }
        return strings(.unknown, strings.edge(desktop.edge))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(strings(.title)).font(.system(size: 23, weight: .bold))
                Spacer()
                HStack(spacing: 6) {
                    Circle()
                        .fill(model.state == .running ? Color.green : Color.secondary.opacity(0.6))
                        .frame(width: 7, height: 7)
                    Text(status).font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            Text(currentPosition).foregroundStyle(.secondary).font(.system(size: 13))
                .padding(.top, 4)
            DisplayMap(model: model, colors: colors).padding(.vertical, 16)
            HStack {
                Text(strings(.target)).fontWeight(.medium)
                Spacer()
                displayPicker
            }
            .frame(height: 26)
            Divider().padding(.vertical, 10)
            HStack {
                Text(strings(.edge)).fontWeight(.medium)
                Spacer()
                edgePicker
            }
            .frame(height: 32)
            Divider().padding(.vertical, 10)
            HStack {
                Label(strings(.language), systemImage: "globe").fontWeight(.medium)
                Spacer()
                languagePicker
            }
            .frame(height: 26)
            VStack(alignment: .leading, spacing: 8) {
                Hint(symbol: model.notice == nil ? "info.circle" : "exclamationmark.circle",
                     text: model.help, warning: model.notice != nil)
                if model.desktop.otherLock && model.edge == .bottom {
                    Hint(symbol: "exclamationmark.triangle", text: strings(.conflict), warning: true)
                }
            }
            .frame(height: 84, alignment: .leading)
            .padding(.vertical, 6)
            HStack(spacing: 10) {
                if model.target != nil {
                    Button(strings(.unlock), action: model.unlock)
                        .controlSize(.large)
                        .disabled(model.busy)
                }
                Button(action: model.apply) {
                    Text(model.actionText).fontWeight(.semibold).frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryAction(colors: colors))
                .disabled(model.actionDisabled)
            }
            Divider().padding(.top, 18).padding(.bottom, 14)
            HStack {
                Button { Desktop.openSettings() } label: {
                    Label(strings(.settings), systemImage: "gearshape")
                }
                Spacer()
                Button(action: updates.check) {
                    Label(strings(.checkForUpdates), systemImage: "arrow.triangle.2.circlepath")
                }
                .disabled(!updates.canCheck)
                Spacer()
                Button(strings(.quit)) { NSApp.terminate(nil) }
                    .keyboardShortcut("q", modifiers: .command)
            }
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 24)
        .padding(.top, 10).padding(.bottom, 18)
        .frame(width: 464)
        .fixedSize(horizontal: true, vertical: true)
    }

    private var languagePicker: some View {
        Menu {
            ForEach(AppLanguage.allCases, id: \.self) { language in
                Button {
                    model.chooseLanguage(language)
                } label: {
                    let name = language.name(in: strings)
                    if language == strings.preference { Label(name, systemImage: "checkmark") }
                    else { Text(name) }
                }
            }
        } label: {
            Text(strings.preference.name(in: strings))
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .accessibilityLabel(strings(.language))
        .accessibilityValue(strings.preference.name(in: strings))
    }

    @ViewBuilder private var displayPicker: some View {
        let screens = model.desktop.layout.displays
        if model.edge == .bottom {
            Menu {
                ForEach(Array(screens.enumerated()), id: \.element.id) { index, item in
                    Button {
                        model.select(item.id)
                    } label: {
                        let display = item.isPrimary ? strings(.primaryName, item.name) : item.name
                        let name = "\(index + 1). \(display)"
                        if model.selected == item.id { Label(name, systemImage: "checkmark") }
                        else { Text(name) }
                    }
                }
            } label: {
                Text(model.desktop.layout.display(model.selected)?.name ?? strings(.noneFound)).lineLimit(1)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .disabled(model.busy)
        } else {
            Text(strings(.managed)).foregroundStyle(.secondary)
        }
    }

    private var edgePicker: some View {
        HStack(spacing: 2) {
            ForEach(DockEdge.allCases, id: \.self) { edge in
                let selected = edge == model.edge
                Button { model.chooseEdge(edge) } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "rectangle.\(edge.rawValue)third.inset.filled")
                            .font(.system(size: 13))
                        Text(strings.edge(edge)).font(.system(size: 12, weight: .medium))
                    }
                    .frame(width: 80, height: 27)
                    .background(selected ? colors.control : .clear, in: RoundedRectangle(cornerRadius: 7))
                    .foregroundStyle(selected ? colors.onControl : .primary)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .disabled(model.busy)
        .padding(3)
        .background(.primary.opacity(0.065), in: RoundedRectangle(cornerRadius: 10))
    }
}

private struct PrimaryAction: ButtonStyle {
    let colors: PanelColors
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(enabled ? colors.onControl : Color.secondary)
            .frame(height: 35)
            .background(enabled ? colors.control : Color.secondary.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 11))
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.74 : 1)
    }
}

private struct Hint: View {
    let symbol: String
    let text: String
    let warning: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: symbol).foregroundStyle(warning ? Color.orange : Color.secondary)
                .frame(width: 15)
            Text(text).lineSpacing(3).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 12))
    }
}
