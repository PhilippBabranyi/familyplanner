import XCTest

/// "On the week page I can set up the way to school, like the pickup." The times of every week are in the menu "⋯".
final class DropoffUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func openSheet() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-week"].waitForExistence(timeout: 10))
        app.buttons["tab-week"].tap()
        let more = app.descendants(matching: .any)["week-more"].firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        more.tap()
        XCTAssertTrue(app.buttons["Wegbringen"].waitForExistence(timeout: 5))
        app.buttons["Wegbringen"].tap()
        return app
    }

    func testTheSheetOffersTheWeekdaysTheStandingDriverAndTheReminder() {
        let app = openSheet()
        XCTAssertTrue(app.switches["dropoff-Mo"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.switches["dropoff-Mo"].value as? String, "1", "Monday to Friday are on from the start")
        XCTAssertEqual(app.switches["dropoff-Sa"].value as? String, "0")
        XCTAssertTrue(app.buttons["dropoff-standing"].exists)
        XCTAssertTrue(app.buttons["dropoff-remind"].exists)
    }

    func testSavingClosesTheSheetAndTheWeekStillWorks() {
        let app = openSheet()
        XCTAssertTrue(app.buttons["dropoff-save"].waitForExistence(timeout: 5))
        app.buttons["dropoff-save"].tap()
        XCTAssertTrue(app.buttons["day-Di"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["dropoff-error"].exists)
    }

    func testCancellingChangesNothing() {
        let app = openSheet()
        XCTAssertTrue(app.buttons["Abbrechen"].waitForExistence(timeout: 5))
        app.buttons["Abbrechen"].tap()
        XCTAssertTrue(app.buttons["day-Di"].waitForExistence(timeout: 5))
    }
}
