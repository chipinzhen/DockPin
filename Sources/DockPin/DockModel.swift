import AppKit
import Combine
import DockLogic

@MainActor
final class DockModel: ObservableObject {
    static let key = "pinnedDisplay"
    @Published private(set) var desktop: Desktop
    @Published private(set) var selected: String?
    @Published private(set) var edge: DockEdge
    @Published private(set) var target: String?
    @Published private(set) var state: LockState = .off
    @Published private(set) var notice: Message?
    @Published private(set) var busy = false

    @Published private(set) var strings = UIStrings(.load())
    @Published private(set) var accents = SystemAccents()

    func chooseLanguage(_ language: AppLanguage) {
        language.save()
        strings = UIStrings(language)
    }

    private let pointer = PointerControl()
    private var recovery = Recovery()
    private var relocation: Task<Void, Never>?
    private var changingEdge = false

    init(desktop: Desktop, saved: String? = nil) {
        self.desktop = desktop
        self.edge = desktop.edge
        self.target = desktop.otherLock ? nil : saved
        self.selected = desktop.layout.display(saved)?.id ?? desktop.current
            ?? desktop.layout.displays.first(where: { $0.isPrimary })?.id ?? desktop.layout.displays.first?.id
        NotificationCenter.default.publisher(for: NSColor.systemColorsDidChangeNotification)
            .receive(on: RunLoop.main)
            .map { _ in SystemAccents() }
            .assign(to: &$accents)
    }

    var previewID: String? {
        edge == .bottom ? selected : desktop.layout.outerDisplay(for: edge)?.id
    }

    var choice: LockState {
        LockState.resolve(target: selected, layout: desktop.layout,
                          separateSpaces: desktop.separateSpaces, edge: edge, authorized: desktop.authorized)
    }

    var changing: Bool { edge != desktop.edge }

    var actionText: String {
        if busy { return strings(changingEdge ? .adjusting : .moving) }
        if changing { return strings(.moveEdge, strings.edge(edge)) }
        if edge != .bottom { return strings(.atEdge, strings.edge(edge)) }
        switch choice {
        case .needsPermission: return strings(.grant)
        case .singleScreen: return strings(.oneDisplay)
        case .sharedSpace: return strings(.openSettings)
        case .blockedBottom: return strings(.arrange)
        case .running:
            if state == .tapFailed { return strings(.retry) }
            if target == selected && state == .running {
                return strings(desktop.current == target ? .pinned : .restore)
            }
            return strings(target == nil ? .lock : .switchTo)
        default: return strings(.select)
        }
    }

    var actionDisabled: Bool {
        if busy { return true }
        if changing { return false }
        if edge != .bottom || selected == nil || choice == .singleScreen { return true }
        return state == .running && target == selected && desktop.current == target
    }

    var help: String {
        if let notice { return strings(notice) }
        if edge != .bottom { return strings(.sides) }
        if changing { return strings(.returnBottom) }
        if state == .disconnected { return strings(.disconnected) }
        if state == .tapFailed { return strings(.tapFailed) }
        switch choice {
        case .singleScreen: return strings(.connect)
        case .sharedSpace: return strings(.spaces)
        case .blockedBottom: return strings(.blocked)
        case .needsPermission:
            return strings(target == nil ? .permission : .permissionUpdate, Desktop.permissionName(in: strings))
        default:
            if state == .running && selected == target {
                return strings(desktop.current == target ? .option : .push)
            }
            return strings(.gesture)
        }
    }

    func select(_ id: String) {
        guard !busy else { return }
        selected = id
        edge = .bottom
        notice = nil
    }

    func chooseEdge(_ edge: DockEdge) {
        guard !busy else { return }
        self.edge = edge
        notice = nil
    }

    func apply() {
        guard !busy else { return }
        refresh()
        guard !actionDisabled else { return }
        notice = nil
        if changing {
            applyEdge(edge)
            return
        }
        switch choice {
        case .needsPermission: Desktop.requestAccess()
        case .sharedSpace: Desktop.openSettings()
        case .blockedBottom: Desktop.openSettings("com.apple.Displays-Settings.extension")
        case .running:
            guard let selected else { return }
            target = selected
            UserDefaults.standard.set(selected, forKey: Self.key)
            recovery = Recovery()
            syncLock()
            if state == .running, desktop.current != selected { move() }
        default: break
        }
    }

    func unlock() {
        relocation?.cancel()
        target = nil
        UserDefaults.standard.removeObject(forKey: Self.key)
        notice = nil
        syncLock()
    }

    private func applyEdge(_ requested: DockEdge) {
        busy = true
        changingEdge = true
        pointer.disable()
        Task {
            let success = Desktop.changeEdge(to: requested)
            if success {
                for _ in 0..<12 {
                    try? await Task.sleep(for: .milliseconds(150))
                    if Desktop.read().edge == requested { break }
                }
            }
            changingEdge = false
            busy = false
            refresh()
            if desktop.edge == requested {
                if requested != .bottom { unlock() }
            } else {
                notice = .automation
            }
        }
    }

    func refresh(checkDrift: Bool = false) {
        let fresh = Desktop.read()
        if fresh != desktop {
            if desktop.layout != fresh.layout {
                relocation?.cancel()
                recovery = Recovery()
                if let target, fresh.layout.display(target) != nil { selected = target }
                if fresh.layout.display(selected) == nil {
                    selected = fresh.current ?? fresh.layout.displays.first?.id
                }
                notice = nil
            }
            if desktop.edge != fresh.edge { edge = fresh.edge; notice = nil }
            if fresh.current == target, fresh.current != desktop.current { notice = nil }
            desktop = fresh
        }
        guard !changingEdge else { return }
        syncLock()
        guard checkDrift, !busy, state == .running, let target else { return }
        if recovery.observe(current: desktop.current, target: target, idle: pointer.idle) { move() }
    }

    private func syncLock() {
        var next = LockState.resolve(target: target, layout: desktop.layout, separateSpaces: desktop.separateSpaces,
                                     edge: desktop.edge, authorized: desktop.authorized)
        if next == .running, let target {
            if !pointer.enable(desktop.layout.barriers(except: target)) { next = .tapFailed }
        }
        if next != .running {
            relocation?.cancel()
            pointer.disable()
        }
        if state != next {
            recovery = Recovery()
            state = next
        }
    }

    private func move() {
        guard let target, let point = desktop.layout.trigger(for: target), !busy else { return }
        recovery.markAttempted()
        busy = true
        relocation = Task { [weak self] in
            guard let self else { return }
            defer { busy = false; relocation = nil }
            guard !Task.isCancelled else { return }
            let completed = await pointer.summon(at: point)
            try? await Task.sleep(for: .milliseconds(320))
            guard !Task.isCancelled, self.target == target else { return }
            refresh()
            if desktop.current != target, state == .running {
                notice = completed ? .unconfirmed : .interrupted
            }
        }
    }

    func stop() {
        relocation?.cancel()
        pointer.disable()
    }
}
