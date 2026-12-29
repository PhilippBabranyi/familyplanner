import XCTest

/// "Everything is pressed to the top a little too much. A bit more space between the name of the page and what follows,
/// and between the days." (Design check, package 7.) The pictures of the pages and dialogs are looked at in review.
final class LayoutUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ seeds: String...) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"] + seeds
        app.launch()
        XCTAssertTrue(app.buttons["tab-start"].waitForExistence(timeout: 10))
        return app
    }

    private func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    /// The name at the top of the page; the menu has the same word further down.
    private func title(_ name: String, in app: XCUIApplication) -> CGRect {
        let texts = app.staticTexts.matching(NSPredicate(format: "label == %@", name))
        XCTAssertTrue(texts.firstMatch.waitForExistence(timeout: 5), "\(name) is missing")
        return texts.allElementsBoundByIndex.map(\.frame).min { $0.minY < $1.minY } ?? .zero
    }

    // MARK: The air

    func testBelowTheNameOfAPageIsTheSameAirEverywhere() {
        let app = launch("-seed-tasks")
        for (tab, name, first) in [
            ("week", "Diese Woche", "week-jump"), ("lists", "Listen", "lists-input"), ("more", "Mehr", "open-occasions")
        ] {
            app.buttons["tab-\(tab)"].tap()
            XCTAssertTrue(element(first, in: app).waitForExistence(timeout: 5))
            let air = element(first, in: app).frame.minY - title(name, in: app).maxY
            XCTAssertGreaterThanOrEqual(air, 16, "\(name): what follows is too close")
            XCTAssertLessThanOrEqual(air, 40, "\(name): what follows is too far away")
        }
        app.buttons["tab-tasks"].tap()
        XCTAssertTrue(app.staticTexts["Wer macht das?"].waitForExistence(timeout: 5))
        let air = app.staticTexts["Wer macht das?"].frame.minY - title("Aufgaben", in: app).maxY
        XCTAssertGreaterThanOrEqual(air, 24, "Aufgaben: the first group is too close")
        XCTAssertLessThanOrEqual(air, 40)
    }

    func testADayStandsCloserToItsOwnCardThanToTheDayBefore() {
        let app = launch()
        app.buttons["tab-week"].tap()
        let heading = app.staticTexts["heading-Mi"]
        XCTAssertTrue(app.staticTexts["heading-Di"].waitForExistence(timeout: 5))
        for _ in 0..<4 where !heading.exists || heading.frame.maxY > app.frame.height * 0.6 {
            app.collectionViews["screen-week"].swipeUp(velocity: .slow)
        }
        XCTAssertTrue(heading.exists)
        let entries = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'entry-'"))
            .allElementsBoundByIndex.map(\.frame)
        let before = entries.map(\.maxY).filter { $0 <= heading.frame.minY + 1 }.max() ?? 0
        let after = entries.map(\.minY).filter { $0 >= heading.frame.maxY - 1 }.min() ?? 0
        XCTAssertGreaterThan(before, 0, "Tuesday has entries")
        XCTAssertGreaterThan(after, 0, "Wednesday has entries")
        let above = heading.frame.minY - before, below = after - heading.frame.maxY
        XCTAssertGreaterThanOrEqual(above, 16, "the days stick together")
        XCTAssertLessThan(below, above, "a heading belongs to what follows")
    }

    func testThePagesOnTopOfAnotherBeginBelowTheWayBack() {
        let app = launch()
        app.buttons["tab-more"].tap()
        for (page, name, first) in [
            ("notifications", "Benachrichtigungen", "push-morning"), ("diagnosis", "Diagnose", "diagnosis-summary"),
            ("occasions", "Anlässe", "occasions-import")
        ] {
            XCTAssertTrue(app.buttons["open-\(page)"].waitForExistence(timeout: 5))
            app.buttons["open-\(page)"].tap()
            XCTAssertTrue(app.collectionViews["screen-\(page)"].waitForExistence(timeout: 5))
            let top = title(name, in: app)
            XCTAssertGreaterThanOrEqual(top.minY, app.backButton.frame.maxY, "\(page): the name lies on the way back")
            XCTAssertTrue(element(first, in: app).waitForExistence(timeout: 5), "\(first) is missing")
            XCTAssertGreaterThanOrEqual(element(first, in: app).frame.minY - top.maxY, 10, page)
            XCTAssertEqual(app.buttons["bell-button"].frame.midY, app.backButton.frame.midY, accuracy: 2, page)
            capture("30-\(page)")
            app.backButton.tap()
        }
        XCTAssertTrue(app.buttons["open-occasions"].waitForExistence(timeout: 5))
        capture("30-more")
    }

    // MARK: Pictures of the dialogs, so that they can be compared side by side

    func testTheDialogsOfTheWeekAndTheBell() {
        let app = launch()
        app.buttons["bell-button"].tap()
        XCTAssertTrue(app.buttons["suggestions-done"].waitForExistence(timeout: 5))
        capture("31-bell")
        app.buttons["suggestions-done"].tap()
        app.buttons["tab-week"].tap()
        for (choice, save) in [("Abholung und Ferien", "pickup-save"), ("Wegbringen", "dropoff-save")] {
            XCTAssertTrue(element("week-more", in: app).waitForExistence(timeout: 5))
            element("week-more", in: app).tap()
            XCTAssertTrue(app.buttons[choice].waitForExistence(timeout: 5))
            app.buttons[choice].tap()
            XCTAssertTrue(app.buttons[save].waitForExistence(timeout: 5))
            capture("31-\(save)")
            app.buttons["Abbrechen"].firstMatch.tap()
            XCTAssertTrue(app.buttons[save].waitForNonExistence(timeout: 5))
        }
    }

    func testTheDialogsBehindThePlus() {
        let app = launch()
        for (choice, save) in [
            ("appointment", "item-save"), ("task", "task-save"), ("absence", "absence-save"),
            ("occasion", "occasion-save")
        ] {
            XCTAssertTrue(app.buttons["add-new"].waitForExistence(timeout: 5))
            app.makeNew(choice)
            XCTAssertTrue(app.buttons[save].waitForExistence(timeout: 5))
            // Return closes the keyboard, so that the whole form is in the picture.
            if app.keyboards.firstMatch.waitForExistence(timeout: 2) { app.typeText("\n") }
            capture("32-\(choice)")
            app.buttons["Abbrechen"].firstMatch.tap()
            XCTAssertTrue(app.buttons[save].waitForNonExistence(timeout: 5))
        }
    }

    func testTheDialogsOfAListAndTheArchive() {
        let app = launch("-seed-long-lists")
        app.buttons["tab-lists"].tap()
        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Einkauf'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.buttons["entry-shop-2"].waitForExistence(timeout: 5))
        capture("33-list")
        app.buttons["entry-shop-2"].tap()
        XCTAssertTrue(app.textFields["list-form-name"].waitForExistence(timeout: 5))
        capture("33-list-item")
        app.buttons["Abbrechen"].firstMatch.tap()
        XCTAssertTrue(app.textFields["list-form-name"].waitForNonExistence(timeout: 5))
    }
}
