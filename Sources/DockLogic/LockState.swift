import Foundation

public enum LockState: Equatable, Sendable {
    case off, disconnected, singleScreen, sharedSpace, vertical, blockedBottom, needsPermission
    case running, tapFailed

    public static func resolve(target: String?, layout: DisplayLayout, separateSpaces: Bool,
                               edge: DockEdge, authorized: Bool) -> Self {
        guard let target else { return .off }
        guard layout.display(target) != nil else { return .disconnected }
        guard layout.displays.count > 1 else { return .singleScreen }
        guard separateSpaces else { return .sharedSpace }
        guard edge == .bottom else { return .vertical }
        guard layout.trigger(for: target) != nil else { return .blockedBottom }
        return authorized ? .running : .needsPermission
    }
}

/// Wait for two observations before acting on drift. A failed automatic move
/// must never keep pulling at the user's pointer. Re-arm on success or a new setup.
public struct Recovery: Sendable {
    private var previous: String?
    public private(set) var attempted = false

    public init() {}

    public mutating func observe(current: String?, target: String, idle: Bool) -> Bool {
        if current == target { self = Recovery() }
        defer { previous = current }
        guard let current, current != target, current == previous, idle, !attempted else { return false }
        attempted = true
        return true
    }

    public mutating func markAttempted() { attempted = true }
}
