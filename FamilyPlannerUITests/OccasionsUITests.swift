import XCTest

/// "I find my birthdays under Mehr, and I can add one." (The demo has invented people only.)
final class OccasionsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func openOccasions() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-more"].waitForExistence(timeout: 10))
        app.buttons["tab-more"].tap()
        XCTAssertTrue(app.buttons["open-occasions"].waitForExistence(timeout: 5))
        app.buttons["open-occasions"].tap()
        return app
    }

    func testTheOccasionsAreANativeListWithTheDemoBirthday() {
        let app = openOccasions()
        XCTAssertTrue(app.collectionViews["screen-occasions"].waitForExistence(timeout: 5))
        let row = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Anna Test")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
    }

    func testANewBirthdayCanBeAdded() {
        let app = openOccasions()
        XCTAssertTrue(app.buttons["add-occasion"].waitForExistence(timeout: 5))
        app.buttons["add-occasion"].tap()
        let name = app.textFields["occasion-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Ben Test")
        app.buttons["occasion-save"].tap()
        let row = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Ben Test")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
    }

    func testBackLeadsToMore() {
        let app = openOccasions()
        app.buttons["occasions-back"].tap()
        XCTAssertTrue(app.collectionViews["screen-more"].waitForExistence(timeout: 5))
    }
}
