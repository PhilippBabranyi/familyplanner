import XCTest

/// "The app forgets where I was: the open list, the day I picked, how far I had scrolled. And I cannot swipe back from
/// the edge." (Design check, package 2.)
final class RememberPlaceUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting", "-seed-long-lists"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-start"].waitForExistence(timeout: 10))
        return app
    }

    private func openList(_ name: String, in app: XCUIApplication) {
        app.buttons["tab-lists"].tap()
        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.buttons["list-add-item"].waitForExistence(timeout: 5))
    }

    /// The finger comes in from the left edge of the screen, as everywhere in iOS.
    private func swipeBack(in app: XCUIApplication) {
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5))
        let far = app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        edge.press(forDuration: 0.05, thenDragTo: far)
    }

    func testAnOpenListIsStillOpenAfterALookAtTheWeek() {
        let app = launch()
        openList("Einkauf", in: app)
        app.buttons["tab-week"].tap()
        XCTAssertTrue(app.collectionViews["screen-week"].waitForExistence(timeout: 5))
        app.buttons["tab-lists"].tap()
        XCTAssertTrue(app.buttons["list-add-item"].waitForExistence(timeout: 5), "the list is still open")
        XCTAssertFalse(app.textFields["lists-input"].exists, "not back at the overview")
    }

    func testAListIsStillScrolledToTheSamePlace() {
        let app = launch()
        openList("Lange Liste", in: app)
        let first = app.staticTexts["Eintrag 01"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        app.swipeUp()
        let entry = app.staticTexts["Eintrag 12"]
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        // Wait until the list stands still.
        var before = entry.frame.minY
        for _ in 0..<10 {
            Thread.sleep(forTimeInterval: 0.5)
            if abs(entry.frame.minY - before) < 1 { break }
            before = entry.frame.minY
        }
        app.buttons["tab-week"].tap()
        XCTAssertTrue(app.collectionViews["screen-week"].waitForExistence(timeout: 5))
        app.buttons["tab-lists"].tap()
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        // The entries are loaded again in the background; that must not throw the list back to the top.
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(entry.frame.minY, before, accuracy: 5, "the list has kept its place")
    }

    func testThePickedDayIsStillPicked() {
        let app = launch()
        app.buttons["tab-week"].tap()
        XCTAssertTrue(app.buttons["day-Fr"].waitForExistence(timeout: 5))
        app.buttons["day-Fr"].tap()
        XCTAssertTrue(app.staticTexts["Klavier"].waitForExistence(timeout: 5))
        app.buttons["tab-tasks"].tap()
        XCTAssertTrue(app.collectionViews["screen-tasks"].waitForExistence(timeout: 5))
        app.buttons["tab-week"].tap()
        XCTAssertTrue(app.staticTexts["Klavier"].waitForExistence(timeout: 5), "Friday is still picked")
    }

    func testTappingWocheAgainLeadsBackToToday() {
        let app = launch()
        app.buttons["tab-week"].tap()
        XCTAssertTrue(app.buttons["week-next"].waitForExistence(timeout: 5))
        app.buttons["week-next"].tap()
        XCTAssertTrue(app.staticTexts["Nächste Woche"].waitForExistence(timeout: 5))
        app.buttons["tab-week"].tap()
        XCTAssertTrue(app.staticTexts["Diese Woche"].waitForExistence(timeout: 5))
        // Today is Tuesday in the demo.
        XCTAssertTrue(app.staticTexts["Zahnarzt anrufen"].waitForExistence(timeout: 5))
    }

    func testTappingListenAgainLeadsBackToAllLists() {
        let app = launch()
        openList("Einkauf", in: app)
        app.buttons["tab-lists"].tap()
        XCTAssertTrue(app.textFields["lists-input"].waitForExistence(timeout: 5))
    }

    func testSwipingFromTheEdgeLeadsBackFromAList() {
        let app = launch()
        openList("Einkauf", in: app)
        swipeBack(in: app)
        XCTAssertTrue(app.textFields["lists-input"].waitForExistence(timeout: 5), "back at all lists")
    }

    func testSwipingFromTheEdgeLeadsBackToMehr() {
        let app = launch()
        app.buttons["tab-more"].tap()
        for (button, screen) in [
            ("open-occasions", "screen-occasions"), ("open-notifications", "screen-notifications"),
            ("open-diagnosis", "screen-diagnosis")
        ] {
            XCTAssertTrue(app.buttons[button].waitForExistence(timeout: 5))
            app.buttons[button].tap()
            XCTAssertTrue(app.collectionViews[screen].waitForExistence(timeout: 5))
            swipeBack(in: app)
            XCTAssertTrue(app.collectionViews["screen-more"].waitForExistence(timeout: 5), "back from \(screen)")
        }
    }
}
