import Testing
@testable import DockPin

@Test func detectsPossibleDockControllers() {
    #expect(Desktop.mayControlDock("DockPin"))
    #expect(Desktop.mayControlDock("DockAnchor Pro"))
    #expect(Desktop.mayControlDock("Lock the DOCK"))
    #expect(!Desktop.mayControlDock("Docker Desktop"))
    #expect(!Desktop.mayControlDock("Dock Clock"))
    #expect(!Desktop.mayControlDock("Pinboard"))
    #expect(!Desktop.mayControlDock("Dock"))
}
