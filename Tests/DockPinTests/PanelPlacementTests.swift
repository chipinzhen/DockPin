import Foundation
import Testing
@testable import DockPin

@Test func menuBarAtSharedEdgeBelongsToLowerDisplay() {
    let lower = CGRect(x: -1440, y: -200, width: 1440, height: 900)
    let upper = lower.offsetBy(dx: 0, dy: lower.height)
    let click = CGPoint(x: -12, y: lower.maxY)
    #expect(PanelPlacement.contains(click, in: lower))
    #expect(!PanelPlacement.contains(click, in: upper))
    #expect(!PanelPlacement.contains(CGPoint(x: 0, y: 680), in: lower))
}

@Test func panelFitsOnSecondaryDisplayWithSideDock() {
    let visible = CGRect(x: -1360, y: -200, width: 1360, height: 870)
    let size = CGSize(width: 420, height: 480)
    for x: CGFloat in [-1420, -650, -4] {
        let origin = PanelPlacement.origin(for: size, at: x, visibleFrame: visible, menuBarBottom: 676)
        let panel = CGRect(origin: origin, size: size)
        #expect(visible.contains(panel))
        #expect(panel.maxY == 662)
        if x == -650 { #expect(panel.midX == x) }
    }
}

@Test func panelClearsAutoHiddenMenuBarAndKeepsTitleBarReachable() {
    let visible = CGRect(x: 0, y: 0, width: 800, height: 600)
    let size = CGSize(width: 420, height: 490)
    let normal = PanelPlacement.origin(for: size, at: 520, visibleFrame: visible, menuBarBottom: 576)
    #expect(normal.y + size.height == 568)
    let small = CGRect(x: 0, y: 0, width: 424, height: 494)
    let tight = PanelPlacement.origin(for: size, at: 400, visibleFrame: small, menuBarBottom: 494)
    #expect(small.contains(CGRect(origin: tight, size: size)))
    let oversized = PanelPlacement.origin(for: size, at: 400, visibleFrame: small, menuBarBottom: 470)
    #expect(oversized.y + size.height == 470)
}
