import XCTest

/// "Scrolling is difficult in the calendar, the tasks and the diagnosis, not only in a list."
/// Every screen has to scroll like the rest of iOS, and swiping an entry to the left has to offer to delete it.
final class NativeScrollingTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// `seed`: the demo starts with long lists, so that a test does not spend minutes typing them in.
    private func launch(seed: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = seed ? ["-uitesting", "-seed-long-lists"] : ["-uitesting"]
        app.launch()
        return app
    }

    /// One entry goes at once and can be taken back; a whole list is asked for first (`question`).
    private func swipeAndDelete(_ entry: XCUIElement, in app: XCUIApplication, asks question: String? = nil) {
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        entry.swipeLeft()
        let delete = app.buttons["Löschen"].firstMatch
        if !delete.waitForExistence(timeout: 5) { print(app.debugDescription) }
        XCTAssertTrue(delete.exists)
        delete.tap()
        if let question {
            XCTAssertTrue(app.staticTexts[question].waitForExistence(timeout: 5), "swiping and tapping Löschen asks")
        } else {
            XCTAssertTrue(app.buttons["undo-button"].waitForExistence(timeout: 5), "it can be taken back")
            XCTAssertFalse(entry.exists)
        }
    }

    func testTheWeekIsAScrollingListAndEntriesCanBeSwipedAway() {
        let app = launch()
        XCTAssertTrue(app.buttons["seed-week"].waitForExistence(timeout: 10))
        app.buttons["seed-week"].tap()
        XCTAssertTrue(app.collectionViews["screen-week"].waitForExistence(timeout: 5), "the week is a native list")
        swipeAndDelete(app.buttons["entry-tue-dentist"], in: app)
    }

    func testTheTasksAreAScrollingListAndEntriesCanBeSwipedAway() {
        let app = launch()
        XCTAssertTrue(app.buttons["tab-tasks"].waitForExistence(timeout: 10))
        app.buttons["tab-tasks"].tap()
        XCTAssertTrue(app.collectionViews["screen-tasks"].waitForExistence(timeout: 5), "the tasks are a native list")
        swipeAndDelete(app.buttons["entry-gift"], in: app)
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
        let app = launch(seed: true)
        XCTAssertTrue(app.buttons["tab-lists"].waitForExistence(timeout: 10))
        app.buttons["tab-lists"].tap()
        let first = row("Lange Liste", in: app)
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
        app.addToList(["Tomaten", "Mehl"])
        XCTAssertTrue(app.entry("Tomaten").waitForExistence(timeout: 5))
        XCTAssertTrue(app.entry("Mehl").waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["list-section-Obst & Gemüse"].exists, "Tomaten sit under their heading")
        XCTAssertTrue(app.buttons["list-section-Backen"].exists, "Mehl sits under its heading")
        // The count sits at the top, on the level of the way back, not next to the name.
        XCTAssertTrue(app.staticTexts["list-progress"].exists || app.otherElements["list-progress"].exists)
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'tick-'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["list-done-header"].waitForExistence(timeout: 5), "the basket appears")
        XCTAssertFalse(app.entry("Tomaten").exists, "a ticked item is folded away")
        app.buttons["list-done-header"].tap()
        XCTAssertTrue(app.entry("Tomaten").waitForExistence(timeout: 5), "it is back when the basket is opened")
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
        app.addToList(["Tomaten", "Mehl"])
        XCTAssertTrue(app.entry("Tomaten").waitForExistence(timeout: 5))
        XCTAssertTrue(app.entry("Mehl").waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["list-section-Backen"].exists)
        app.entry("Mehl").swipeRight()
        XCTAssertTrue(app.buttons["Verschieben"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["Verschieben"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Obst & Gemüse"].waitForExistence(timeout: 5))
        app.buttons["Obst & Gemüse"].tap()
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: app.buttons["list-section-Backen"])
        waitForExpectations(timeout: 5)
        // Putting them in order by hand: in the menu, and "Fertig" leads out of it.
        app.chooseInListMenu("Reihenfolge ändern")
        XCTAssertTrue(app.buttons["list-reorder-done"].waitForExistence(timeout: 5))
        app.buttons["list-reorder-done"].tap()
        XCTAssertTrue(app.buttons["list-reorder-done"].waitForNonExistence(timeout: 5))
    }

    func testSortingShowsAPreviewFirstAndOnlyThenChangesTheList() throws {
        let app = launch(seed: true)
        app.buttons["tab-lists"].tap()
        let shopping = row("Einkauf", in: app)
        XCTAssertTrue(shopping.waitForExistence(timeout: 5))
        shopping.tap()
        XCTAssertTrue(app.entry("Mehl").waitForExistence(timeout: 5))
        app.chooseInListMenu("Sortieren")
        XCTAssertTrue(app.buttons["sort-apply"].waitForExistence(timeout: 5), "a preview is shown first")
        XCTAssertTrue(app.staticTexts["sort-merges"].exists || app.otherElements["sort-merges"].exists)
        capture("33-list-sort")
        app.buttons["sort-cancel"].tap()
        XCTAssertFalse(app.buttons["sort-apply"].waitForExistence(timeout: 1))
        XCTAssertEqual(app.entries("Tomaten").count, 2, "nothing changed after cancelling")
        app.chooseInListMenu("Sortieren")
        XCTAssertTrue(app.buttons["sort-apply"].waitForExistence(timeout: 5))
        app.buttons["sort-apply"].tap()
        XCTAssertFalse(app.buttons["sort-apply"].waitForExistence(timeout: 2))
        let one = NSPredicate(format: "count == 1")
        expectation(for: one, evaluatedWith: app.entries("Tomaten"))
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
        XCTAssertTrue(app.textFields["list-quick-add"].waitForExistence(timeout: 5))
        app.backButton.tap()
    }
}
