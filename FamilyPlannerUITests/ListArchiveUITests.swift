import XCTest

/// "I want to close the Christmas shopping list, not delete it. It goes into an archive that is always closed."
final class ListArchiveUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func row(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    /// A native list only builds the rows that are on the screen, and the archive is at the end of 16 lists.
    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        var tries = 0
        while !element.exists && tries < 8 {
            app.swipeUp()
            tries += 1
        }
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
        XCTAssertTrue(app.buttons["tab-lists"].waitForExistence(timeout: 5), "back at the overview")
        let header = app.buttons["lists-archive-header"]
        scrollTo(header, in: app)
        XCTAssertTrue(header.exists, "the archive is at the end")
        XCTAssertFalse(row("Einkauf", in: app).exists, "the archive is closed, the list is not shown")

        header.tap()
        let archived = row("Einkauf", in: app)
        scrollTo(archived, in: app)
        XCTAssertTrue(archived.exists, "it is in the archive")
        archived.tap()
        XCTAssertTrue(app.buttons["list-archive"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["list-archive"].label, "Wieder öffnen")
        app.buttons["list-archive"].tap()
        app.buttons["list-back"].tap()
        XCTAssertTrue(row("Einkauf", in: app).waitForExistence(timeout: 5))
        for _ in 0..<8 where !app.buttons["lists-archive-header"].exists { app.swipeUp() }
        XCTAssertFalse(app.buttons["lists-archive-header"].exists, "nothing is archived anymore")
    }
}
