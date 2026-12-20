import XCTest

/// "When I come back from editing an entry of a list, the list does not scroll anymore."
final class ListScrollTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func addItem(_ name: String, in app: XCUIApplication) {
        app.buttons["list-add-item"].tap()
        let field = app.textFields["list-form-name"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(name)
        app.buttons["list-form-save"].tap()
        XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 5))
    }

    func testTheListStillScrollsAfterAnEntryWasEdited() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"]
        app.launch()

        XCTAssertTrue(app.buttons["tab-lists"].waitForExistence(timeout: 10))
        app.buttons["tab-lists"].tap()
        let input = app.textFields["lists-input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText("Lange Liste")
        app.buttons["lists-add"].tap()
        XCTAssertTrue(app.buttons["list-add-item"].waitForExistence(timeout: 5))
        let names = (1...20).map { "Eintrag \(String(format: "%02d", $0))" }
        names.forEach { addItem($0, in: app) }

        // Edit the first entry and come back.
        app.staticTexts[names[0]].tap()
        XCTAssertTrue(app.textFields["list-form-name"].waitForExistence(timeout: 5))
        app.buttons["list-form-save"].tap()
        let first = app.staticTexts[names[0]]
        XCTAssertTrue(first.waitForExistence(timeout: 5))

        let before = first.frame.minY
        app.swipeUp()
        XCTAssertLessThan(first.frame.minY, before - 100, "the list has to move when the finger swipes up")
    }
}
