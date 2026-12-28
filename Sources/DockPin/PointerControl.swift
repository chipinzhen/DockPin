import AppKit
import DockLogic

@MainActor
final class PointerControl {
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var barriers: [CGRect] = []
    private let signature: Int64 = 0x446F636B50696E
    private var interrupted = false
    private var moving = false

    var idle: Bool {
        !anyButtonDown && CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .mouseMoved) > 1.5
    }

    private var anyButtonDown: Bool { NSEvent.pressedMouseButtons != 0 }

    func enable(_ newBarriers: [CGRect]) -> Bool {
        barriers = newBarriers
        if let tap, CFMachPortIsValid(tap) {
            if !CGEvent.tapIsEnabled(tap: tap) { CGEvent.tapEnable(tap: tap, enable: true) }
            return CGEvent.tapIsEnabled(tap: tap)
        }
        removeTap()
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: 1 << CGEventType.mouseMoved.rawValue,
            callback: { _, kind, event, ref in
                if let ref {
                    // This source is installed exclusively on the main run loop.
                    MainActor.assumeIsolated {
                        Unmanaged<PointerControl>.fromOpaque(ref).takeUnretainedValue().filter(kind, event)
                    }
                }
                return Unmanaged.passUnretained(event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque()
        ), let runSource = CFMachPortCreateRunLoopSource(nil, port, 0) else { return false }
        tap = port
        source = runSource
        CFRunLoopAddSource(CFRunLoopGetMain(), runSource, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        return CGEvent.tapIsEnabled(tap: port)
    }

    private func filter(_ kind: CGEventType, _ event: CGEvent) {
        if kind == .tapDisabledByTimeout || kind == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return
        }
        guard kind == .mouseMoved, event.getIntegerValueField(.eventSourceUserData) != signature else { return }
        if moving { interrupted = true }
        guard !event.flags.contains(.maskAlternate),
              let point = DisplayLayout.clampedPoint(event.location, barriers: barriers) else { return }
        event.location = point
        event.setIntegerValueField(.mouseEventDeltaY, value: 0)
        CGWarpMouseCursorPosition(point)
    }

    private func removeTap() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        source = nil
        tap = nil
    }

    func disable() {
        removeTap()
        barriers = []
    }

    /// Reproduce the native downward gesture, with no clicks. Never restore
    /// the old position over a user's own movement or a drag.
    func summon(at edge: CGPoint) async -> Bool {
        guard !moving, !anyButtonDown, let origin = CGEvent(source: nil)?.location,
              let source = CGEventSource(stateID: .privateState) else { return false }
        source.localEventsSuppressionInterval = 0
        interrupted = false
        moving = true
        defer {
            if !interrupted && !anyButtonDown {
                CGWarpMouseCursorPosition(origin)
                post(origin, delta: 0, source: source)
            }
            moving = false
        }
        let start = CGPoint(x: edge.x, y: edge.y - 30)
        CGWarpMouseCursorPosition(start)
        post(start, delta: 0, source: source)
        for step in 1...28 {
            do { try await Task.sleep(for: .milliseconds(24)) } catch { return false }
            guard !interrupted, !anyButtonDown else { return false }
            let point = CGPoint(x: edge.x, y: min(start.y + CGFloat(step) * 6, edge.y))
            post(point, delta: 6, source: source)
        }
        return true
    }

    private func post(_ point: CGPoint, delta: Int64, source: CGEventSource) {
        guard let event = CGEvent(mouseEventSource: source, mouseType: .mouseMoved,
                                  mouseCursorPosition: point, mouseButton: .left) else { return }
        event.setIntegerValueField(.eventSourceUserData, value: signature)
        event.setIntegerValueField(.mouseEventDeltaY, value: delta)
        event.setIntegerValueField(.mouseEventDeltaX, value: 0)
        event.post(tap: .cghidEventTap)
    }
}
