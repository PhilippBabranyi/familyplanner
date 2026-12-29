import XCTest

/// "A new task is written down as quickly as a new appointment: what, until when, who. The rest can wait."
/// (Design check, package 7.) Today is Tuesday, 24 November 2026 in the demo.
final class TaskFormUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func openForm() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"]
        app.launch()
        XCTAssertTrue(app.buttons["add-new"].waitForExistence(timeout: 10))
        app.makeNew("task")
        let title = app.textFields["task-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        expectation(for: NSPredicate(format: "hasKeyboardFocus == true"), evaluatedWith: title)
        waitForExpectations(timeout: 5)
        return app
    }

    /// The switch itself is at the right end of its line.
    private func turnOn(_ id: String, in app: XCUIApplication) {
        let line = app.switches[id]
        for _ in 0..<4 where !line.isHittable { app.swipeUp() }
        line.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
    }

    func testANewTaskNeedsOnlyItsNameADayAndAPerson() {
        let app = openForm()
        XCTAssertFalse(app.buttons["task-save"].isEnabled, "it has no name yet")
        app.typeText("Turnbeutel suchen")
        capture("34-new-task-typing")
        XCTAssertTrue(app.buttons["task-day-Morgen"].isHittable, "the day is above the keyboard")
        app.typeText("\n")
        XCTAssertTrue(app.buttons["task-day-none"].isSelected, "a task needs no day")
        XCTAssertTrue(app.buttons["task-for-none"].isSelected, "and nobody yet")
        app.buttons["task-day-Morgen"].tap()
        app.buttons["task-for-Sam"].tap()
        XCTAssertTrue(app.buttons["task-day-Morgen"].isSelected)
        XCTAssertFalse(app.buttons["task-day-none"].isSelected)
        capture("34a-new-task")
        app.buttons["task-save"].tap()
        XCTAssertTrue(app.textFields["task-title"].waitForNonExistence(timeout: 5))
        app.buttons["tab-tasks"].tap()
        let entry = app.entry("Turnbeutel suchen")
        for _ in 0..<4 where !entry.waitForExistence(timeout: 2) { app.swipeUp() }
        XCTAssertTrue(entry.exists)
        XCTAssertTrue(entry.label.contains("morgen"), entry.label)
    }

    func testAnotherDayBringsItsCalendarAndATimeNeedsADay() {
        let app = openForm()
        app.typeText("Paket abholen\n")
        XCTAssertFalse(app.switches["task-has-time"].isEnabled, "a time without a day means nothing")
        app.buttons["task-day-other"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["task-date"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["task-day-other"].isSelected)
        turnOn("task-has-time", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["task-time"].firstMatch.waitForExistence(timeout: 5))
        capture("34b-new-task-time")
    }

    func testRepeatingAsksOnlyWhatItNeeds() {
        let app = openForm()
        app.typeText("Blumen gießen\n")
        XCTAssertFalse(app.buttons["rhythm-weekday-Di"].exists, "how it repeats is only asked if it does")
        turnOn("task-repeat", in: app)
        let tuesday = app.buttons["rhythm-weekday-Di"]
        XCTAssertTrue(tuesday.waitForExistence(timeout: 5))
        expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: tuesday)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(tuesday.isSelected, "today is Tuesday in the demo")
        XCTAssertTrue(app.buttons["task-save"].isEnabled)
        capture("34c-new-task-repeats")
    }
}
