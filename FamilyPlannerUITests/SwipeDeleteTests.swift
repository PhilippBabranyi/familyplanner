import XCTest

/// "I swipe an entry to the left and tap Löschen: it is gone, nobody asks me, and Rückgängig brings it back."
/// The cover that closes an open entry once sat on top of the button, so the tap only closed the entry.
final class SwipeDeleteTests: XCTestCase {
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

    private func openShoppingList(in app: XCUIApplication) {
        app.buttons["tab-lists"].tap()
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Einkauf'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.entry("Mehl").waitForExistence(timeout: 5))
    }

    private func delete(_ entry: XCUIElement, in app: XCUIApplication) {
        entry.swipeLeft()
        // The system's own swipe button.
        let delete = app.buttons["Löschen"].firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        delete.tap()
        XCTAssertTrue(entry.waitForNonExistence(timeout: 5), "the tap reaches the button, and it is gone at once")
    }

    func testADeletedArticleComesBackWithRückgängig() {
        let app = launch()
        openShoppingList(in: app)
        delete(app.entry("Mehl"), in: app)
        let undo = app.buttons["undo-button"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        capture("13-undo-in-a-list")
        let bar = app.descendants(matching: .any)["undo-bar"].firstMatch
        XCTAssertLessThanOrEqual(bar.frame.maxY, app.textFields["list-quick-add"].frame.minY, "it covers no field")
        XCTAssertGreaterThanOrEqual(undo.frame.height, 43.5, "big enough for a finger")
        undo.tap()
        XCTAssertTrue(app.entry("Mehl").waitForExistence(timeout: 5))
        XCTAssertTrue(undo.waitForNonExistence(timeout: 5))
    }

    func testADeletedBirthdayComesBackWithRückgängig() {
        let app = launch()
        app.buttons["tab-more"].tap()
        app.buttons["open-occasions"].tap()
        // Only in the list: the offer to take it back says the name as well.
        let anna = app.collectionViews["screen-occasions"].staticTexts
            .matching(NSPredicate(format: "label CONTAINS %@", "Anna Test")).firstMatch
        XCTAssertTrue(anna.waitForExistence(timeout: 5))
        delete(anna, in: app)
        // The offer stays while one goes to another page.
        app.buttons["tab-tasks"].tap()
        XCTAssertTrue(app.buttons["undo-button"].waitForExistence(timeout: 2))
        app.buttons["undo-button"].tap()
        app.buttons["tab-more"].tap()
        XCTAssertTrue(anna.waitForExistence(timeout: 5))
    }

    // MARK: Nothing is hidden behind a long press

    func testAListCanBeRenamedAndCopiedFromItsMenu() {
        let app = launch()
        openShoppingList(in: app)
        app.chooseInListMenu("Umbenennen")
        let question = app.alerts["Liste umbenennen"]
        XCTAssertTrue(question.waitForExistence(timeout: 5))
        let field = question.textFields.firstMatch
        XCTAssertEqual(field.value as? String, "Einkauf", "the old name is there to be changed")
        field.tap()
        field.typeText(" Markt")
        question.buttons["Sichern"].tap()
        XCTAssertTrue(app.staticTexts["Einkauf Markt"].waitForExistence(timeout: 5), "the page has the new name")

        app.chooseInListMenu("Kopieren")
        let copy = app.alerts["Liste kopieren"]
        XCTAssertTrue(copy.waitForExistence(timeout: 5))
        copy.buttons["Kopieren"].tap()
        XCTAssertTrue(app.staticTexts["Einkauf Markt (Kopie)"].waitForExistence(timeout: 5), "the copy is open")
        XCTAssertTrue(app.entry("Mehl").waitForExistence(timeout: 5))
    }

    func testAWholeListIsStillAskedFor() {
        let app = launch()
        openShoppingList(in: app)
        app.chooseInListMenu("Liste löschen")
        XCTAssertTrue(app.staticTexts["Liste löschen?"].waitForExistence(timeout: 5))
        app.buttons["Löschen"].firstMatch.tap()
        XCTAssertTrue(app.textFields["lists-input"].waitForExistence(timeout: 5), "back at all lists")
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Einkauf'")).firstMatch
        XCTAssertFalse(row.exists)
    }
}
