import XCTest

/// "I want to close the Christmas shopping list, not delete it. It goes into an archive that is always closed."
final class ListArchiveUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func row(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    func testAListGoesIntoTheClosedArchiveAndCanComeBack() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting", "-seed-long-lists"]
        app.launch()
        app.buttons["tab-lists"].tap()
        XCTAssertFalse(app.buttons["lists-archive-header"].exists, "no archive while nothing is archived")
        let shopping = row("Einkauf", in: app)
        XCTAssertTrue(shopping.waitForExistence(timeout: 5))
        shopping.tap()

        XCTAssertTrue(app.buttons["list-archive"].waitForExistence(timeout: 5))
        app.buttons["list-archive"].tap()
        XCTAssertTrue(app.buttons["lists-archive-header"].waitForExistence(timeout: 5), "back at the overview")
        XCTAssertFalse(row("Einkauf", in: app).exists, "the archive is closed, the list is not shown")

        app.buttons["lists-archive-header"].tap()
        let archived = row("Einkauf", in: app)
        XCTAssertTrue(archived.waitForExistence(timeout: 5), "it is in the archive")
        archived.tap()
        XCTAssertTrue(app.buttons["list-archive"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["list-archive"].label, "Wieder öffnen")
        app.buttons["list-archive"].tap()
        app.buttons["list-back"].tap()
        XCTAssertTrue(row("Einkauf", in: app).waitForExistence(timeout: 5))
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: app.buttons["lists-archive-header"])
        waitForExpectations(timeout: 5)
    }
}
