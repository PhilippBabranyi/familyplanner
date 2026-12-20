import XCTest

/// Walks through the main screens and attaches a screenshot of each.
/// CI exports these attachments as build artifacts, so the app can be reviewed without a Mac.
final class ScreenshotTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testCaptureMainScreens() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"]
        app.launch()

        XCTAssertTrue(app.buttons["seed-week"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Zahnarzt anrufen"].waitForExistence(timeout: 5), "The start card shows today")
        capture("01-start")

        app.buttons["seed-week"].tap()
        XCTAssertTrue(app.staticTexts["Diese Woche"].waitForExistence(timeout: 5))
        capture("02-week-tuesday")

        app.buttons["day-Do"].tap()
        XCTAssertTrue(app.staticTexts["16:20"].waitForExistence(timeout: 5), "Thursday pickup exception is shown")
        capture("03-week-thursday")

        app.buttons["tab-tasks"].tap()
        // Tasks with a person run right away: finishing one moves it to "Fertig".
        XCTAssertTrue(app.buttons["advance-gift"].waitForExistence(timeout: 5))
        capture("05-tasks")
        app.buttons["advance-gift"].tap()
        XCTAssertTrue(app.buttons["status-Fertig"].waitForExistence(timeout: 5))

        // Create a task through the plus button.
        app.buttons["add-task"].tap()
        let titleField = app.textFields["task-title"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 5))
        titleField.tap()
        titleField.typeText("Fahrrad reparieren")
        capture("05b-new-task")
        app.buttons["task-save"].tap()
        // A task nobody has yet lands in "Neu". Choosing a person starts it.
        XCTAssertTrue(app.staticTexts["Fahrrad reparieren"].waitForExistence(timeout: 5))
        capture("05c-task-new")
        app.staticTexts["Fahrrad reparieren"].tap()
        XCTAssertTrue(app.buttons["assign-Sam"].waitForExistence(timeout: 5))
        capture("05d-assign")
        app.buttons["assign-Sam"].tap()
        XCTAssertTrue(app.buttons["lane-Sam"].waitForExistence(timeout: 5))
        capture("05e-task-running")

        // Shopping is a kind of list now.
        XCTAssertTrue(app.buttons["tab-lists"].waitForExistence(timeout: 5))
        app.buttons["tab-lists"].tap()
        XCTAssertTrue(app.buttons["lists-kind"].waitForExistence(timeout: 5))
        capture("06a-lists")
        addShoppingListWithTomatoes(in: app)
        capture("06b-shopping-list")

        // The dandelion button leads back to the start screen from anywhere.
        XCTAssertTrue(app.buttons["tab-start"].waitForExistence(timeout: 5))
        app.buttons["tab-start"].tap()
        XCTAssertTrue(app.buttons["seed-week"].waitForExistence(timeout: 5))
    }

    /// Creates a list "Wocheneinkauf" with one item. Shopping is a kind of list, and it is the default kind.
    private func addShoppingListWithTomatoes(in app: XCUIApplication) {
        let input = app.textFields["lists-input"]
        input.tap()
        input.typeText("Wocheneinkauf")
        app.buttons["lists-add"].tap()
        XCTAssertTrue(app.buttons["list-add-item"].waitForExistence(timeout: 5))
        app.buttons["list-add-item"].tap()
        let itemName = app.textFields["list-form-name"]
        XCTAssertTrue(itemName.waitForExistence(timeout: 5))
        itemName.tap()
        itemName.typeText("Tomaten")
        app.buttons["list-form-save"].tap()
        XCTAssertTrue(app.staticTexts["Tomaten"].waitForExistence(timeout: 5))
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
