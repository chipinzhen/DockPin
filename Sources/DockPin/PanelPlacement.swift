import Foundation

enum PanelPlacement {
    static func contains(_ point: CGPoint, in frame: CGRect) -> Bool {
        // AppKit's top edge belongs to the screen with the menu bar at that edge.
        point.x >= frame.minX && point.x < frame.maxX &&
            point.y > frame.minY && point.y <= frame.maxY
    }

    static func origin(for size: CGSize, at x: CGFloat, visibleFrame: CGRect,
                       menuBarBottom: CGFloat) -> CGPoint {
        // Keep space for a temporarily revealed menu bar on a full-screen desktop.
        let top = min(visibleFrame.maxY, menuBarBottom)
        let freeWidth = max(0, visibleFrame.width - size.width)
        let inset = min(8, freeWidth / 2)
        let left = min(max(x - size.width / 2, visibleFrame.minX + inset),
                       visibleFrame.minX + freeWidth - inset)
        let gap = min(8, max(0, top - visibleFrame.minY - size.height))
        return CGPoint(x: left, y: top - size.height - gap)
    }
}
