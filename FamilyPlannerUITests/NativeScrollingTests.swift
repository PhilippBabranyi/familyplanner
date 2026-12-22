import XCTest

/// "Scrolling is difficult in the calendar, the tasks and the diagnosis, not only in a list."
/// Every screen has to scroll like the rest of iOS, and swiping an entry to the left has to ask for deletion.
final class NativeScrollingTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"]
        app.launch()
        return app
    }

    private func swipeAndDelete(_ entry: XCUIElement, in app: XCUIApplication, asks question: String) {
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        entry.swipeLeft()
        let delete = app.buttons["Löschen"].firstMatch
        if !delete.waitForExistence(timeout: 5) { print(app.debugDescription) }
        XCTAssertTrue(delete.exists)
        delete.tap()
        XCTAssertTrue(app.staticTexts[question].waitForExistence(timeout: 5), "swiping and tapping Löschen asks")
    }

    func testTheWeekIsAScrollingListAndEntriesCanBeSwipedAway() {
        let app = launch()
        XCTAssertTrue(app.buttons["seed-week"].waitForExistence(timeout: 10))
        app.buttons["seed-week"].tap()
        XCTAssertTrue(app.collectionViews["screen-week"].waitForExistence(timeout: 5), "the week is a native list")
        swipeAndDelete(app.staticTexts["Zahnarzt anrufen"], in: app, asks: "Termin löschen?")
    }

    func testTheTasksAreAScrollingListAndEntriesCanBeSwipedAway() {
        let app = launch()
        XCTAssertTrue(app.buttons["tab-tasks"].waitForExistence(timeout: 10))
        app.buttons["tab-tasks"].tap()
        XCTAssertTrue(app.collectionViews["screen-tasks"].waitForExistence(timeout: 5), "the tasks are a native list")
        swipeAndDelete(app.staticTexts["Geschenk für Oma besorgen"], in: app, asks: "Aufgabe löschen?")
    }

    func testTheListOverviewIsAScrollingListAndEntriesCanBeSwipedAway() {
        let app = launch()
        XCTAssertTrue(app.buttons["tab-lists"].waitForExistence(timeout: 10))
        app.buttons["tab-lists"].tap()
        createList("Urlaub", in: app)
        XCTAssertTrue(app.collectionViews["screen-lists"].waitForExistence(timeout: 5), "the overview is a native list")
        swipeAndDelete(app.collectionViews["screen-lists"].cells.element(boundBy: 1), in: app, asks: "Liste löschen?")
    }

    func testALongListOverviewMovesWhenTheFingerSwipesUp() {
        let app = launch()
        XCTAssertTrue(app.buttons["tab-lists"].waitForExistence(timeout: 10))
        app.buttons["tab-lists"].tap()
        let names = (1...14).map { "Liste \(String(format: "%02d", $0))" }
        for name in names { createList(name, in: app) }
        let first = row(names[0], in: app)
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        let before = first.frame.minY
        app.swipeUp()
        XCTAssertTrue(!first.exists || first.frame.minY < before - 100, "the overview has to move")
    }

    func testTheDiagnosisCanBeScrolled() {
        let app = launch()
        XCTAssertTrue(app.buttons["tab-more"].waitForExistence(timeout: 10))
        app.buttons["tab-more"].tap()
        app.buttons["open-diagnosis"].tap()
        XCTAssertTrue(
            app.collectionViews["screen-diagnosis"].waitForExistence(timeout: 5),
            "the diagnosis is a native list"
        )
    }

    func testMoreAndNotificationsAreNativeListsToo() {
        let app = launch()
        XCTAssertTrue(app.buttons["tab-more"].waitForExistence(timeout: 10))
        app.buttons["tab-more"].tap()
        XCTAssertTrue(app.collectionViews["screen-more"].waitForExistence(timeout: 5), "Mehr is a native list")
        app.buttons["open-notifications"].tap()
        XCTAssertTrue(
            app.collectionViews["screen-notifications"].waitForExistence(timeout: 5),
            "the notifications are a native list"
        )
    }

    func testTickedItemsMoveIntoAFoldedBottomArea() {
        let app = launch()
        XCTAssertTrue(app.buttons["tab-lists"].waitForExistence(timeout: 10))
        app.buttons["tab-lists"].tap()
        let input = app.textFields["lists-input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText("Einkauf")
        app.buttons["lists-add"].tap()
        for name in ["Tomaten", "Mehl"] {
            app.buttons["list-add-item"].tap()
            let field = app.textFields["list-form-name"]
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            field.tap()
            field.typeText(name)
            app.buttons["list-form-save"].tap()
            XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 5))
        }
        XCTAssertTrue(app.buttons["list-section-Obst & Gemüse"].exists, "Tomaten sit under their heading")
        XCTAssertTrue(app.buttons["list-section-Backen"].exists, "Mehl sits under its heading")
        // The count sits at the top right, on the level of the way back, not next to the name.
        XCTAssertTrue(app.staticTexts["list-progress"].exists || app.otherElements["list-progress"].exists)
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'list-tick-'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["list-done-header"].waitForExistence(timeout: 5), "the basket appears")
        XCTAssertFalse(app.staticTexts["Tomaten"].exists, "a ticked item is folded away")
        app.buttons["list-done-header"].tap()
        XCTAssertTrue(app.staticTexts["Tomaten"].waitForExistence(timeout: 5), "it is back when the basket is opened")
    }

    func testAnItemCanBeMovedUnderAnotherHeading() {
        let app = launch()
        XCTAssertTrue(app.buttons["tab-lists"].waitForExistence(timeout: 10))
        app.buttons["tab-lists"].tap()
        let input = app.textFields["lists-input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText("Einkauf")
        app.buttons["lists-add"].tap()
        for name in ["Tomaten", "Mehl"] {
            app.buttons["list-add-item"].tap()
            let field = app.textFields["list-form-name"]
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            field.tap()
            field.typeText(name)
            app.buttons["list-form-save"].tap()
            XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 5))
        }
        XCTAssertTrue(app.buttons["list-section-Backen"].exists)
        app.staticTexts["Mehl"].swipeRight()
        XCTAssertTrue(app.buttons["Verschieben"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["Verschieben"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Obst & Gemüse"].waitForExistence(timeout: 5))
        app.buttons["Obst & Gemüse"].tap()
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: app.buttons["list-section-Backen"])
        waitForExpectations(timeout: 5)
        XCTAssertTrue(app.buttons["list-reorder"].exists, "the way to reorder is offered")
    }

    func testSortingShowsAPreviewFirstAndOnlyThenChangesTheList() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"]
        app.launch()
        app.buttons["tab-lists"].tap()
        createList("Einkauf", in: app)
        app.buttons["tab-lists"].tap()
        row("Einkauf", in: app).tap()
        for name in ["Tomaten", "Mehl", "Tomaten"] {
            app.buttons["list-add-item"].tap()
            let field = app.textFields["list-form-name"]
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            field.tap()
            field.typeText(name)
            app.buttons["list-form-save"].tap()
            XCTAssertTrue(app.staticTexts[name].firstMatch.waitForExistence(timeout: 5))
        }
        app.buttons["list-sort"].tap()
        XCTAssertTrue(app.buttons["sort-apply"].waitForExistence(timeout: 5), "a preview is shown first")
        XCTAssertTrue(app.staticTexts["sort-merges"].exists || app.otherElements["sort-merges"].exists)
        app.buttons["sort-cancel"].tap()
        XCTAssertFalse(app.buttons["sort-apply"].waitForExistence(timeout: 1))
        XCTAssertEqual(app.staticTexts.matching(identifier: "Tomaten").count, 2, "nothing changed after cancelling")
        app.buttons["list-sort"].tap()
        XCTAssertTrue(app.buttons["sort-apply"].waitForExistence(timeout: 5))
        app.buttons["sort-apply"].tap()
        XCTAssertFalse(app.buttons["sort-apply"].waitForExistence(timeout: 2))
        let one = NSPredicate(format: "count == 1")
        expectation(for: one, evaluatedWith: app.staticTexts.matching(identifier: "Tomaten"))
        waitForExpectations(timeout: 5)
    }

    /// The row of a list in the overview, whatever the system makes of it (a cell, a button).
    private func row(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    /// Creates a list, which opens it, and goes back to the overview.
    private func createList(_ name: String, in app: XCUIApplication) {
        let input = app.textFields["lists-input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText(name)
        app.buttons["lists-add"].tap()
        XCTAssertTrue(app.buttons["list-back"].waitForExistence(timeout: 5))
        app.buttons["list-back"].tap()
    }
}
