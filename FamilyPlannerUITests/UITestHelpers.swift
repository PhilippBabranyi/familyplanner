import XCTest

extension XCUIApplication {
    /// The way back in the bar at the top; the system draws it, so it has no identifier of ours.
    var backButton: XCUIElement { navigationBars.firstMatch.buttons.firstMatch }

    /// The finger comes in from the left edge of the screen, as everywhere in iOS.
    func swipeBack() {
        let edge = coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5))
        let far = coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        edge.press(forDuration: 0.05, thenDragTo: far)
    }
}
