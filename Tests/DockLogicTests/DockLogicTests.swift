import CoreGraphics
import Testing
@testable import DockLogic

private let left = Display(id: "hp", name: "HP Z24q G3", bounds: .init(x: -2048, y: 144, width: 2048, height: 1152))
private let right = Display(id: "p27", name: "P27H2V", bounds: .init(x: 0, y: 0, width: 2208, height: 1242), isPrimary: true)
private let layout = DisplayLayout([left, right])

@Test func dualMonitorTarget() {
    #expect(layout.trigger(for: left.id) == CGPoint(x: -1024, y: 1295))
    #expect(layout.trigger(for: right.id) == CGPoint(x: 1104, y: 1241))
    #expect(layout.outerDisplay(for: .left) == left)
    #expect(layout.outerDisplay(for: .right) == right)
}

@Test func onlyNonTargetBottomIsGuarded() {
    let bars = layout.barriers(except: "hp")
    #expect(bars == [CGRect(x: 0, y: 1240, width: 2208, height: 2)])
    #expect(DisplayLayout.clampedPoint(.init(x: 1200, y: 1241.5), barriers: bars) == CGPoint(x: 1200, y: 1239))
    #expect(DisplayLayout.clampedPoint(.init(x: 1200, y: 1239), barriers: bars) == nil)
    #expect(DisplayLayout.clampedPoint(.init(x: -1200, y: 1295.5), barriers: bars) == nil)
    #expect(DisplayLayout.clampedPoint(.init(x: 2208, y: 1241), barriers: bars) == nil)
}

@Test func stackedDisplaysLeavePassage() {
    let below = Display(id: "below", name: "below", bounds: CGRect(x: 0, y: 1242, width: 2208, height: 800))
    let stack = DisplayLayout([right, below])
    #expect(stack.trigger(for: right.id) == nil)
    #expect(stack.barriers(except: right.id).isEmpty)
    #expect(stack.barriers(except: below.id).isEmpty)
    #expect(LockState.resolve(target: right.id, layout: stack, separateSpaces: true,
                              edge: .bottom, authorized: true) == .blockedBottom)
}

@Test func partialOverlapPreservesCrossings() {
    let lowerA = Display(id: "a", name: "A", bounds: CGRect(x: 400, y: 1242, width: 700, height: 700))
    let lowerB = Display(id: "b", name: "B", bounds: CGRect(x: 1300, y: 1242, width: 1000, height: 700))
    let stack = DisplayLayout([right, lowerA, lowerB])
    #expect(stack.bottomSpans(right) == [0..<400, 1100..<1300])
    #expect(stack.trigger(for: right.id) == CGPoint(x: 200, y: 1241))
    let bars = stack.barriers(except: lowerA.id)
    #expect(DisplayLayout.clampedPoint(.init(x: 699, y: 1241), barriers: bars) == nil)
    #expect(DisplayLayout.clampedPoint(.init(x: 1299, y: 1241), barriers: bars) != nil)
}

@Test func disconnectAndResume() {
    let one = DisplayLayout([right])
    #expect(one.barriers(except: left.id).isEmpty)
    #expect(layout.barriers(except: "gone").isEmpty)
    func resolve(_ id: String?, on setup: DisplayLayout) -> LockState {
        LockState.resolve(target: id, layout: setup, separateSpaces: true, edge: .bottom, authorized: true)
    }
    #expect(resolve(nil, on: layout) == .off)
    #expect(resolve(left.id, on: one) == .disconnected)
    #expect(resolve(right.id, on: one) == .singleScreen)
    #expect(resolve(left.id, on: DisplayLayout([right, left])) == .running)
}

@Test func lockRequirements() {
    #expect(LockState.resolve(target: left.id, layout: layout, separateSpaces: false,
                              edge: .bottom, authorized: true) == .sharedSpace)
    #expect(LockState.resolve(target: left.id, layout: layout, separateSpaces: true,
                              edge: .right, authorized: true) == .vertical)
    #expect(LockState.resolve(target: left.id, layout: layout, separateSpaces: true,
                              edge: .bottom, authorized: false) == .needsPermission)
}

@Test func previewMatchesRealPlacement() {
    let size = CGSize(width: 388, height: 144)
    let hp = layout.previewFrame(left, in: size)
    let p27 = layout.previewFrame(right, in: size)
    #expect(hp.maxX < p27.minX)
    #expect(hp.minY > p27.minY)
    #expect(hp.maxY > p27.maxY)
    #expect(hp.width < p27.width)
    #expect(CGRect(origin: .zero, size: size).contains(hp.union(p27)))
}

@Test func recoveryRequiresStableEvidenceAndIdlePointer() {
    var r = Recovery()
    func observe(_ id: String?, idle: Bool = true) -> Bool {
        r.observe(current: id, target: "wanted", idle: idle)
    }
    #expect(!observe("other"))
    #expect(!observe(nil))
    #expect(!observe("other"))
    #expect(!observe("other", idle: false))
    #expect(observe("other"))
    #expect(!observe("other"))
    #expect(!observe("wanted"))
    #expect(!observe("other"))
    #expect(observe("other"))
}

@Test func failedManualMoveIsNotRepeated() {
    var r = Recovery()
    r.markAttempted()
    for _ in 0..<20 {
        let repeatMove = r.observe(current: "other", target: "wanted", idle: true)
        #expect(!repeatMove)
    }
}
