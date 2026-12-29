import XCTest

/// "All tasks look alike, what is overdue is at the top, and I choose who does a new one right in its line."
/// (Design check, package 6.) Today is Tuesday, 24 November 2026 in the demo.
final class TasksUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting", "-seed-tasks"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-tasks"].waitForExistence(timeout: 10))
        app.buttons["tab-tasks"].tap()
        XCTAssertTrue(app.buttons["entry-book"].waitForExistence(timeout: 5))
        return app
    }

    func testWhatIsOverdueIsAtTheTopAndSaysSinceWhen() {
        let app = launch()
        capture("14-tasks")
        let late = app.buttons["entry-book"]
        XCTAssertEqual(late.label, "Buch zurückgeben, überfällig seit Freitag, Bücherei schließt um 18 Uhr")
        XCTAssertLessThan(late.frame.minY, app.buttons["entry-bike"].frame.minY)
        XCTAssertLessThan(app.buttons["entry-bike"].frame.minY, app.buttons["entry-gift"].frame.minY)
        XCTAssertEqual(app.buttons["entry-bike"].label, "Fahrrad reparieren, bis Samstag")
    }

    func testNewTasksStandBelowEachOtherAndArePassedOnInTheirLine() {
        let app = launch()
        let costume = app.buttons["entry-costume"], course = app.buttons["entry-course"]
        XCTAssertTrue(costume.exists)
        XCTAssertLessThan(costume.frame.maxY, course.frame.minY + 1, "below each other, what is due first at the top")
        XCTAssertEqual(costume.frame.minX, course.frame.minX, accuracy: 1)
        XCTAssertFalse(app.buttons["tick-costume"].exists, "first somebody has to do it")
        let sam = app.buttons["assign-costume-Sam"]
        XCTAssertGreaterThanOrEqual(sam.frame.width, 43.5)
        XCTAssertGreaterThanOrEqual(sam.frame.height, 43.5)
        XCTAssertLessThanOrEqual(costume.frame.maxX, app.buttons["assign-costume-Alex"].frame.minX + 1)
        sam.tap()
        // Now it is on Sam's list and has a circle.
        let circle = app.buttons["tick-costume"]
        for _ in 0..<4 where !circle.waitForExistence(timeout: 2) { app.swipeUp() }
        XCTAssertTrue(circle.exists)
        XCTAssertFalse(app.buttons["assign-costume-Sam"].exists)
    }

    func testSomebodyWithoutAButtonIsBehindTheDots() {
        let app = launch()
        app.descendants(matching: .any)["assign-course-others"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Kim"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Haushaltshilfe"].exists)
        app.buttons["Kim"].tap()
        let list = app.buttons["lane-Kim"]
        for _ in 0..<4 where !list.waitForExistence(timeout: 2) { app.swipeUp() }
        XCTAssertTrue(list.exists)
    }

    func testTheCircleFinishesATaskAndTakesItBack() {
        let app = launch()
        app.buttons["tick-book"].tap()
        XCTAssertTrue(app.buttons["entry-book"].waitForNonExistence(timeout: 5))
        let finished = app.buttons["status-Fertig"]
        for _ in 0..<5 where !finished.isHittable { app.swipeUp() }
        finished.tap()
        let circle = app.buttons["tick-book"]
        for _ in 0..<3 where !circle.waitForExistence(timeout: 2) { app.swipeUp() }
        XCTAssertEqual(circle.label, "Buch zurückgeben wieder öffnen")
        circle.tap()
        for _ in 0..<5 where !app.buttons["entry-dentist"].exists { app.swipeDown() }
        XCTAssertTrue(app.buttons["entry-book"].waitForExistence(timeout: 5), "back at the top of the list")
    }

    func testATapOpensTheTaskAndDeletingThereCanBeTakenBack() {
        let app = launch()
        app.buttons["entry-gift"].tap()
        XCTAssertTrue(app.textFields["task-title"].waitForExistence(timeout: 5))
        let delete = app.buttons["task-delete"]
        for _ in 0..<5 where !delete.exists || !delete.isHittable { app.swipeUp() }
        delete.tap()
        XCTAssertTrue(app.textFields["task-title"].waitForNonExistence(timeout: 5), "no question in between")
        XCTAssertTrue(app.buttons["undo-button"].waitForExistence(timeout: 5))
        app.buttons["undo-button"].tap()
        XCTAssertTrue(app.entry("Geschenk für Oma besorgen").waitForExistence(timeout: 5))
    }
}
