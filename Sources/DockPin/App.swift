import AppKit
import SwiftUI
import DockLogic

@main
@MainActor
final class DockPinApp: NSObject, NSApplicationDelegate {
    private var item: NSStatusItem!
    private var window: NSWindow!
    private var model: DockModel!
    private var refreshTimer: Timer?

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        if CommandLine.arguments.contains("--diagnose") {
            let desktop = Desktop.read()
            print("separateSpaces=\(desktop.separateSpaces) edge=\(desktop.edge.rawValue) permission=\(desktop.authorized) possibleConflict=\(desktop.otherLock)")
            for display in desktop.layout.displays {
                let reachable = desktop.layout.trigger(for: display.id) != nil
                print("\(display.name) \(display.bounds) primary=\(display.isPrimary) reachable=\(reachable) hasDock=\(desktop.current == display.id)")
            }
            return
        }
        #if DEBUG
        if CommandLine.arguments.contains("--preview") {
            preview()
            return
        }
        #endif
        let delegate = DockPinApp()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        model = DockModel(desktop: .read(), saved: UserDefaults.standard.string(forKey: DockModel.key))
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.target = self
        item.button?.action = #selector(openFromStatusItem(_:))
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        item.button?.image = NSImage(systemSymbolName: "dock.rectangle", accessibilityDescription: "DockPin")
            ?? NSImage(systemSymbolName: "display", accessibilityDescription: "DockPin")
        item.button?.image?.isTemplate = true

        // Give AppKit ownership of the fixed panel size. Reciprocal hosting and
        // window minimum sizes can trigger a layout feedback loop on macOS 27.
        let host = NSHostingView(rootView: DockPanel(model: model, updates: UpdateChecker()))
        let contentSize = host.fittingSize
        host.sizingOptions = []
        window = NSWindow(contentRect: CGRect(origin: .zero, size: contentSize),
                          styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.contentView = host
        window.title = "DockPin"
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.center()

        NotificationCenter.default.addObserver(self, selector: #selector(displaysChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        for event in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification,
                      NSWorkspace.activeSpaceDidChangeNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(displaysChanged),
                                                               name: event, object: nil)
        }
        refreshTimer = Timer.scheduledTimer(timeInterval: 1.25, target: self,
                                            selector: #selector(check), userInfo: nil, repeats: true)
        refreshTimer?.tolerance = 0.25
        showWindow()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return true
    }

    @objc private func openFromStatusItem(_ sender: NSStatusBarButton) {
        // The menu bar can appear on a different display than the button's window.
        let click = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { PanelPlacement.contains(click, in: $0.frame) }
            ?? sender.window?.screen ?? NSScreen.main
        if let screen {
            if window.isVisible && !window.isOnActiveSpace { window.orderOut(nil) }
            let origin = PanelPlacement.origin(for: window.frame.size, at: click.x,
                                               visibleFrame: screen.visibleFrame,
                                               menuBarBottom: screen.frame.maxY - NSStatusBar.system.thickness)
            window.setFrameOrigin(origin)
        }
        showWindow()
    }

    private func showWindow() {
        displaysChanged()
        if NSApp.isHidden { NSApp.unhide(nil) }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        // Activation can be deferred while macOS is handling a menu bar click.
        window.orderFrontRegardless()
    }

    @objc private func displaysChanged() {
        model.refresh()
        updateTooltip()
    }

    @objc private func check() {
        guard window.isVisible || model.target != nil else { return }
        model.refresh(checkDrift: true)
        updateTooltip()
    }

    private func updateTooltip() {
        if model.state == .running, let target = model.desktop.layout.display(model.target) {
            item.button?.toolTip = model.strings(.targetTooltip, target.name)
        } else {
            item.button?.toolTip = model.strings(.tooltip)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        refreshTimer?.invalidate()
        model.stop()
    }

    #if DEBUG
    private static func preview() {
        let model = DockModel(desktop: .read())
        let host = NSHostingView(rootView: DockPanel(model: model, updates: UpdateChecker())
            .background(Color(nsColor: .windowBackgroundColor)))
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: host.fittingSize),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        func save(_ name: String) {
            host.frame.size = host.fittingSize
            window.setContentSize(host.fittingSize)
            host.layoutSubtreeIfNeeded()
            host.displayIfNeeded()
            let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
            host.cacheDisplay(in: host.bounds, to: rep)
            let png = rep.representation(using: .png, properties: [:])!
            try! png.write(to: URL(fileURLWithPath: ".build/\(name).png"))
        }
        save("panel")
        window.appearance = NSAppearance(named: .aqua)
        save("light")
        window.appearance = NSAppearance(named: .darkAqua)
        save("dark")
        if let alternate = model.desktop.layout.displays.first(where: { $0.id != model.selected }) {
            model.select(alternate.id)
            save("alternate")
        }
        model.chooseEdge(.left)
        save("side")
    }
    #endif
}
