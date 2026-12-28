import CoreGraphics
import Foundation

public enum DockEdge: String, CaseIterable, Sendable {
    case left, bottom, right
}

/// All bounds and pointer positions use Quartz global points, y increasing downward.
public struct Display: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let bounds: CGRect
    public let isPrimary: Bool

    public init(id: String, name: String, bounds: CGRect, isPrimary: Bool = false) {
        self.id = id
        self.name = name
        self.bounds = bounds
        self.isPrimary = isPrimary
    }
}

public struct DisplayLayout: Equatable, Sendable {
    public let displays: [Display]

    public init(_ displays: [Display]) {
        self.displays = displays
    }

    public func display(_ id: String?) -> Display? {
        displays.first { $0.id == id }
    }

    /// Subtract the spans that lead to another display. The cursor must still
    /// be able to travel down through shared edges, including partial ones.
    func bottomSpans(_ screen: Display) -> [Range<CGFloat>] {
        let rect = screen.bounds
        var spans = [rect.minX..<rect.maxX]
        for other in displays where other.id != screen.id {
            let below = other.bounds
            guard below.minY <= rect.maxY, below.maxY > rect.maxY else { continue }
            spans = spans.flatMap { span -> [Range<CGFloat>] in
                let start = max(span.lowerBound, below.minX)
                let end = min(span.upperBound, below.maxX)
                guard start < end else { return [span] }
                return [span.lowerBound..<start, end..<span.upperBound].filter { !$0.isEmpty }
            }
        }
        return spans
    }

    public func trigger(for id: String) -> CGPoint? {
        guard let screen = display(id),
              let span = bottomSpans(screen).max(by: { $0.width < $1.width }),
              span.width >= 8 else { return nil }
        return CGPoint(x: floor(span.lowerBound + span.width / 2), y: screen.bounds.maxY - 1)
    }

    public func barriers(except id: String) -> [CGRect] {
        guard trigger(for: id) != nil else { return [] }
        return displays.filter { $0.id != id }.flatMap { screen in
            bottomSpans(screen).map { span in
                CGRect(x: span.lowerBound, y: screen.bounds.maxY - 2, width: span.width, height: 2)
            }
        }
    }

    public static func clampedPoint(_ point: CGPoint, barriers: [CGRect]) -> CGPoint? {
        guard let bar = barriers.first(where: { $0.contains(point) }) else { return nil }
        return CGPoint(x: point.x, y: bar.minY - 1)
    }

    public func outerDisplay(for edge: DockEdge) -> Display? {
        switch edge {
        case .bottom: nil
        case .left: displays.min { $0.bounds.minX < $1.bounds.minX }
        case .right: displays.max { $0.bounds.maxX < $1.bounds.maxX }
        }
    }

    public func previewFrame(_ screen: Display, in size: CGSize) -> CGRect {
        let total = displays.reduce(CGRect.null) { $0.union($1.bounds) }
        guard size.width > 0, size.height > 0, total.width > 0, total.height > 0 else { return .zero }
        let scale = min(size.width / total.width, size.height / total.height)
        let bounds = screen.bounds
        let rect = CGRect(
            x: size.width / 2 + (bounds.minX - total.midX) * scale,
            y: size.height / 2 + (bounds.minY - total.midY) * scale,
            width: bounds.width * scale, height: bounds.height * scale
        )
        let gap = min(5, min(rect.width, rect.height) / 10)
        return rect.insetBy(dx: gap, dy: gap)
    }
}

private extension Range where Bound == CGFloat {
    var width: CGFloat { upperBound - lowerBound }
}
