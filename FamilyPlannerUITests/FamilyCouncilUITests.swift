import XCTest

/// "Under Mehr I find the Familienrat: what waits for a decision."
final class FamilyCouncilUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testTheFamilyCouncilOpensFromMoreAndLeadsBack() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-more"].waitForExistence(timeout: 10))
        app.buttons["tab-more"].tap()
        XCTAssertTrue(app.buttons["open-council"].waitForExistence(timeout: 5))
        app.buttons["open-council"].tap()
        XCTAssertTrue(app.collectionViews["screen-council"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Familienrat"].exists)
        app.swipeBack()
        XCTAssertTrue(app.collectionViews["screen-more"].waitForExistence(timeout: 5))
    }
}
