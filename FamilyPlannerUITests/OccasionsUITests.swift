import XCTest

/// "I find my birthdays under Mehr, and I can add one." (The demo has invented people only.)
final class OccasionsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func openOccasions() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-more"].waitForExistence(timeout: 10))
        app.buttons["tab-more"].tap()
        XCTAssertTrue(app.buttons["open-occasions"].waitForExistence(timeout: 5))
        app.buttons["open-occasions"].tap()
        return app
    }

    func testTheOccasionsAreANativeListWithTheDemoBirthday() {
        let app = openOccasions()
        XCTAssertTrue(app.collectionViews["screen-occasions"].waitForExistence(timeout: 5))
        let row = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Anna Test")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
    }

    func testANewBirthdayCanBeAdded() {
        let app = openOccasions()
        XCTAssertTrue(app.collectionViews["screen-occasions"].waitForExistence(timeout: 5))
        app.makeNew("occasion")
        let name = app.textFields["occasion-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Ben Test")
        app.buttons["occasion-save"].tap()
        let row = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Ben Test")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
    }

    func testBackLeadsToMore() {
        let app = openOccasions()
        XCTAssertTrue(app.collectionViews["screen-occasions"].waitForExistence(timeout: 5))
        app.backButton.tap()
        XCTAssertTrue(app.collectionViews["screen-more"].waitForExistence(timeout: 5))
    }

    func testBirthdaysCanBeImportedFromTheContacts() {
        let app = openOccasions()
        XCTAssertTrue(app.buttons["occasions-import"].waitForExistence(timeout: 5))
        app.buttons["occasions-import"].tap()
        let clara = app.buttons["contact-Clara Beispiel"]
        XCTAssertTrue(clara.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["contact-Anna Test"].exists, "Anna is in the list already")
        app.buttons["contacts-import"].tap()
        let row = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Clara Beispiel")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
    }

    func testTheOccasionsCanBeSearchedAndSwitchedToAToZ() {
        let app = openOccasions()
        let search = app.textFields["occasions-search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("oma")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Oma Test")).firstMatch
            .waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Anna Test")).firstMatch
            .exists, "the search hides the others")
        search.typeText("zzz")
        XCTAssertTrue(app.staticTexts["occasions-no-match"].waitForExistence(timeout: 5))
        app.buttons["occasions-search-clear"].tap()
        XCTAssertTrue(app.buttons["A bis Z"].waitForExistence(timeout: 5))
        app.buttons["A bis Z"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Anna Test")).firstMatch
            .waitForExistence(timeout: 5))
    }

    func testTheContactImportCanSelectNoneAllAndSearch() {
        let app = openOccasions()
        XCTAssertTrue(app.buttons["occasions-import"].waitForExistence(timeout: 5))
        app.buttons["occasions-import"].tap()
        XCTAssertTrue(app.buttons["contact-Clara Beispiel"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["contacts-count"].label, "2 von 2")
        app.buttons["contacts-select-none"].tap()
        XCTAssertEqual(app.staticTexts["contacts-count"].label, "0 von 2")
        XCTAssertFalse(app.buttons["contacts-import"].isEnabled, "nothing picked, nothing to import")
        app.buttons["contacts-select-all"].tap()
        XCTAssertEqual(app.staticTexts["contacts-count"].label, "2 von 2")
        XCTAssertTrue(app.buttons["contacts-import"].isEnabled)
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Dora")
        XCTAssertTrue(app.buttons["contact-Dora Muster"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["contact-Clara Beispiel"].exists, "the search hides the others")
    }

    func testTheNotificationSettingsOfferTheReminderTimeForOccasions() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-more"].waitForExistence(timeout: 10))
        app.buttons["tab-more"].tap()
        XCTAssertTrue(app.buttons["open-notifications"].waitForExistence(timeout: 5))
        app.buttons["open-notifications"].tap()
        // A menu picker can show up as a button or as a pop-up button: look for the identifier among all elements.
        // The list only draws what is on the screen: scroll down to the row, found by its title or its identifier.
        let list = app.collectionViews["screen-notifications"]
        XCTAssertTrue(list.waitForExistence(timeout: 8))
        let title = app.staticTexts["Anlässe: wie früh"]
        let setting = app.descendants(matching: .any)["occasion-days"]
        var tries = 0
        while !title.exists && !setting.exists && tries < 6 {
            list.swipeUp()
            tries += 1
        }
        XCTAssertTrue(title.exists || setting.exists)
    }
}
