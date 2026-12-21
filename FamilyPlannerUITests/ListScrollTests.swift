import XCTest

/// "When I come back from editing an entry of a list, the list does not scroll anymore."
final class ListScrollTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// A native list only builds the rows that are on the screen, so only the first entries can be looked for.
    private func addItem(_ name: String, in app: XCUIApplication, verify: Bool) {
        app.buttons["list-add-item"].tap()
        let field = app.textFields["list-form-name"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(name)
        app.buttons["list-form-save"].tap()
        if verify { XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 5)) }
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
        for (index, name) in names.enumerated() { addItem(name, in: app, verify: index < 3) }

        // Edit the first entry and come back.
        app.staticTexts[names[0]].tap()
        XCTAssertTrue(app.textFields["list-form-name"].waitForExistence(timeout: 5))
        app.buttons["list-form-save"].tap()
        let first = app.staticTexts[names[0]]
        XCTAssertTrue(first.waitForExistence(timeout: 5))

        let before = first.frame.minY
        app.swipeUp()
        // A native list drops the rows that left the screen, so a moved entry may be gone altogether.
        let moved = !first.exists || first.frame.minY < before - 100
        XCTAssertTrue(moved, "the list has to move when the finger swipes up")
    }
}
