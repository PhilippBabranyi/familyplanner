import XCTest

/// "I swipe an entry to the left and tap Löschen: I am asked whether to delete it."
/// The cover that closes an open entry once sat on top of the button, so the tap only closed the entry.
final class SwipeDeleteTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testTappingLöschenAfterASwipeAsksForConfirmation() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"]
        app.launch()

        XCTAssertTrue(app.buttons["tab-shopping"].waitForExistence(timeout: 10))
        app.buttons["tab-shopping"].tap()
        let item = app.buttons["item-tomatoes"]
        XCTAssertTrue(item.waitForExistence(timeout: 5))
        item.swipeLeft()

        XCTAssertTrue(app.buttons["swipe-delete"].firstMatch.waitForExistence(timeout: 5))
        // Every row has a hidden Löschen button; only the one that the swipe uncovered can be tapped.
        let visibleButton = app.buttons.matching(identifier: "swipe-delete").allElementsBoundByIndex
            .first { $0.isHittable }
        guard let visibleButton else { return XCTFail("the swipe uncovers the Löschen button") }
        visibleButton.tap()

        XCTAssertTrue(app.staticTexts["Artikel löschen?"].waitForExistence(timeout: 5),
                      "the tap reaches the button and asks, instead of only closing the entry")
    }
}
