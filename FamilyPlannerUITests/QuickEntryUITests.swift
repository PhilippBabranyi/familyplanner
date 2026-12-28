import XCTest

/// "Writing something down has to be quick: several articles without anything closing in between, and the plus offers
/// the same wherever I am." (Design check, package 5.)
final class QuickEntryUITests: XCTestCase {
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
        XCTAssertTrue(app.textFields["list-quick-add"].waitForExistence(timeout: 5))
    }

    private func waitForCursor(in field: XCUIElement) {
        expectation(for: NSPredicate(format: "hasKeyboardFocus == true"), evaluatedWith: field)
        waitForExpectations(timeout: 5)
    }

    // MARK: The field at the bottom of a list

    func testThreeArticlesOneAfterTheOtherWithoutAnythingClosing() {
        let app = launch()
        openList("Einkauf", in: app)
        let field = app.textFields["list-quick-add"]
        capture("10-list-field")
        field.tap()
        // One tap for all of them: after return the cursor is still in the field, and the field is empty again.
        for (line, name) in [("3x Eier", "Eier"), ("Butter", "Butter"), ("Zwiebeln 1 kg", "Zwiebeln")] {
            app.typeText(line + "\n")
            XCTAssertTrue(app.entry(name).waitForExistence(timeout: 5), "\(name) is on the list")
            waitForCursor(in: field)
            XCTAssertNotEqual(field.value as? String, line, "the field is ready for the next one")
        }
        capture("10b-list-typing")
        XCTAssertEqual(app.entry("Eier").label, "Eier, 3x")
        XCTAssertEqual(app.entry("Zwiebeln").label, "Zwiebeln, 1 kg")
        app.typeText("\n")
        XCTAssertTrue(app.buttons["tab-lists"].waitForExistence(timeout: 5))
        capture("10c-list-filled")
    }

    func testTheFieldStandsAboveTheMenuAndTheLastEntryAboveTheField() {
        let app = launch()
        openList("Lange Liste", in: app)
        let field = app.textFields["list-quick-add"]
        XCTAssertLessThan(field.frame.maxY, app.buttons["tab-lists"].frame.minY, "the menu does not cover the field")
        XCTAssertTrue(field.isHittable)
        XCTAssertEqual(
            app.buttons["entry-long-1"].frame.maxY, app.buttons["entry-long-2"].frame.minY, accuracy: 0.5,
            "the lines of a card belong together, without a gap"
        )
        let last = app.entry("Eintrag 20")
        for _ in 0..<6 where !last.exists || last.frame.maxY > field.frame.minY { app.swipeUp() }
        XCTAssertTrue(last.exists)
        XCTAssertLessThanOrEqual(last.frame.maxY, field.frame.minY, "the end of the list is not hidden")
    }

    func testATapOnAnEntryOpensItAndTheCircleTicksItOff() {
        let app = launch()
        openList("Einkauf", in: app)
        app.buttons["entry-shop-2"].tap()
        let name = app.textFields["list-form-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(name.value as? String, "Mehl")
        app.buttons["Abbrechen"].tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        app.buttons["tick-shop-2"].tap()
        XCTAssertTrue(app.buttons["list-done-header"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["entry-shop-2"].exists, "it is in the basket")
    }

    // MARK: The plus

    func testThePlusOffersTheSameOnEveryPage() {
        let app = launch()
        let choices = ["appointment", "task", "list", "absence", "occasion"].map { "new-\($0)" }
        func check(_ page: String) {
            let plus = app.buttons["add-new"]
            XCTAssertTrue(plus.waitForExistence(timeout: 5), "no plus on \(page)")
            plus.tap()
            XCTAssertTrue(app.buttons[choices[0]].waitForExistence(timeout: 5), "nothing to choose on \(page)")
            for id in choices { XCTAssertTrue(app.buttons[id].exists, "\(id) is missing on \(page)") }
            for id in ["photo-suggest", "paste-text", "recipe-suggest"] {
                XCTAssertTrue(app.descendants(matching: .any)[id].exists, "\(id) is missing on \(page)")
            }
            if page == "start" { capture("11-new") }
            app.buttons["Abbrechen"].firstMatch.tap()
            XCTAssertTrue(app.buttons[choices[0]].waitForNonExistence(timeout: 5))
        }
        for tab in ["start", "week", "tasks", "lists", "more"] {
            app.buttons["tab-\(tab)"].tap()
            check(tab)
        }
        // Also one level deeper.
        app.buttons["open-occasions"].tap()
        XCTAssertTrue(app.collectionViews["screen-occasions"].waitForExistence(timeout: 5))
        check("occasions")
        openList("Einkauf", in: app)
        check("a list")
    }

    // MARK: A new appointment

    func testANewAppointmentNeedsOnlyItsNameADayAndAPerson() {
        let app = launch()
        app.makeNew("appointment")
        let title = app.textFields["item-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        waitForCursor(in: title)
        // Nothing has to be tapped before typing.
        app.typeText("Impftermin")
        capture("12-new-appointment-typing")
        // Return closes the keyboard.
        app.typeText("\n")
        app.buttons["item-day-Morgen"].tap()
        app.buttons["item-for-Kim"].tap()
        XCTAssertTrue(app.buttons["item-day-Morgen"].isSelected)
        XCTAssertFalse(app.buttons["item-day-Heute"].isSelected)
        XCTAssertTrue(app.buttons["item-for-Kim"].isSelected)
        capture("12a-new-appointment")
        app.buttons["item-save"].tap()
        XCTAssertTrue(title.waitForNonExistence(timeout: 5))
        app.buttons["tab-week"].tap()
        XCTAssertTrue(app.buttons["day-Mi"].waitForExistence(timeout: 5))
        app.buttons["day-Mi"].tap()
        let entry = app.entry("09:00 Uhr, Impftermin")
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        XCTAssertTrue(entry.label.contains("Kim"), entry.label)
    }

    func testTheRestOfAnAppointmentIsOneLineEach() {
        let app = launch()
        app.makeNew("appointment")
        XCTAssertTrue(app.textFields["item-title"].waitForExistence(timeout: 5))
        app.typeText("Schwimmen\n")
        let series = app.switches["item-series"]
        for _ in 0..<4 where !series.isHittable { app.swipeUp() }
        capture("12b-new-appointment-more")
        XCTAssertFalse(app.buttons["weekday-Di"].exists, "how it repeats is only asked if it does")
        // The switch itself is at the right end of its line.
        series.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        // The new line would be below the screen; the form goes to it by itself.
        let tuesday = app.buttons["weekday-Di"]
        XCTAssertTrue(tuesday.waitForExistence(timeout: 5))
        expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: tuesday)
        waitForExpectations(timeout: 5)
        capture("12c-new-appointment-repeats")
        XCTAssertTrue(tuesday.isSelected, "today is Tuesday in the demo")
        XCTAssertTrue(app.buttons["item-save"].isEnabled)
    }

    func testInTheWeekANewAppointmentBeginsWithTheDayThatIsLookedAt() {
        let app = launch()
        app.buttons["tab-week"].tap()
        XCTAssertTrue(app.buttons["day-Mi"].waitForExistence(timeout: 5))
        app.buttons["day-Mi"].tap()
        XCTAssertTrue(app.buttons["day-Mi"].isSelected)
        app.makeNew("appointment")
        XCTAssertTrue(app.buttons["item-day-Morgen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["item-day-Morgen"].isSelected, "Wednesday is tomorrow")
    }
}
