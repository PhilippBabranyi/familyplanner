import XCTest

/// "On Home I can act: say who picks up, open what is next, tick off a task. And the card never lies on a seed."
/// (Design check, package 3.) `-seed-full-day` gives the fullest day: more than Home shows, and a question on top.
final class HomeUITests: XCTestCase {
    private let seeds = ["week", "tasks", "lists", "occasions"]

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(fullDay: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"] + (fullDay ? ["-seed-full-day", "-seed-long-lists"] : [])
        app.launch()
        XCTAssertTrue(app.buttons["seed-week"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["entry-tue-dentist"].waitForExistence(timeout: 5), "the card shows today")
        return app
    }

    private func entries(in app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'entry-'"))
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func checkTheSeedsAreFree(in app: XCUIApplication) {
        let card = app.staticTexts["home-title"].frame.minY
        let screen = app.windows.firstMatch.frame
        let bell = app.buttons["bell-button"].frame
        var before: [CGRect] = []
        for name in seeds {
            let seed = app.buttons["seed-\(name)"]
            XCTAssertTrue(seed.exists && seed.isHittable, "\(name) cannot be tapped")
            XCTAssertLessThan(seed.frame.maxY, card, "the card lies on \(name)")
            XCTAssertGreaterThanOrEqual(seed.frame.minX, screen.minX, "\(name) leaves the screen")
            XCTAssertLessThanOrEqual(seed.frame.maxX, screen.maxX, "\(name) leaves the screen")
            XCTAssertFalse(seed.frame.intersects(bell), "\(name) lies under the bell")
            XCTAssertFalse(before.contains { $0.intersects(seed.frame) }, "\(name) lies on another seed")
            before.append(seed.frame)
        }
    }

    // MARK: Room for the flower

    func testOnTheFullestDayEverySeedCanBeSeenAndTapped() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["home-question"].exists)
        XCTAssertTrue(app.staticTexts["home-bring"].exists)
        XCTAssertEqual(entries(in: app).count, 3, "at most the next three")
        checkTheSeedsAreFree(in: app)
        capture("01b-home-full-day")
    }

    func testOnANormalDayTheSeedsAreFreeAsWell() {
        checkTheSeedsAreFree(in: launch(fullDay: false))
    }

    // MARK: Decide

    func testThePersonChosenOnHomeIsShownInTheWeek() {
        let app = launch()
        XCTAssertEqual(app.staticTexts["home-question"].label, "Wer holt Kim um 15:20 ab?")
        for name in ["Alex", "Sam"] {
            let button = app.buttons["home-ask-\(name)"]
            XCTAssertGreaterThanOrEqual(button.frame.height, 43.5, "big enough for a finger")
            XCTAssertGreaterThanOrEqual(button.frame.width, 43.5)
        }
        app.buttons["home-ask-Alex"].tap()
        XCTAssertTrue(app.staticTexts["home-question"].waitForNonExistence(timeout: 5), "decided, so it is gone")
        app.buttons["seed-week"].tap()
        let pickup = app.buttons["entry-pickup-KIM-2026-11-24"]
        XCTAssertTrue(pickup.waitForExistence(timeout: 5))
        XCTAssertTrue(pickup.label.contains("Alex"), pickup.label)
    }

    // MARK: A tap opens it, the circle ticks it off

    func testATapOnAnAppointmentOpensIt() {
        let app = launch()
        app.buttons["entry-tue-dentist"].tap()
        let title = app.textFields["item-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.value as? String, "Zahnarzt anrufen")
    }

    func testATapOnATaskOpensIt() {
        let app = launch()
        app.buttons["entry-form"].tap()
        let title = app.textFields["task-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.value as? String, "Formular abgeben")
    }

    func testATapOnTheWayToSchoolOpensIt() {
        let app = launch()
        app.buttons["entry-dropoff-KIM-2026-11-24"].tap()
        XCTAssertTrue(app.buttons["way-person-Sam"].waitForExistence(timeout: 5))
        app.buttons["way-person-Alex"].tap()
        app.buttons["way-save"].tap()
        let changed = NSPredicate(format: "label CONTAINS 'Alex'")
        expectation(for: changed, evaluatedWith: app.buttons["entry-dropoff-KIM-2026-11-24"])
        waitForExpectations(timeout: 5)
    }

    func testTheCircleTicksATaskOffAndTheNextEntryMovesUp() {
        let app = launch()
        XCTAssertFalse(app.buttons["entry-tue-cake"].exists, "the fourth entry waits")
        app.buttons["tick-form"].tap()
        XCTAssertTrue(app.buttons["entry-form"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["entry-tue-cake"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["tick-tue-dentist"].exists, "an appointment has no circle")
        app.buttons["tab-tasks"].tap()
        XCTAssertTrue(app.collectionViews["screen-tasks"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Formular abgeben"].exists, "done, so it is not listed as running")
    }

    // MARK: The seeds carry news

    func testTheSeedsSayWhatIsNew() {
        let app = launch()
        XCTAssertEqual(app.buttons["seed-week"].label, "Woche, 8 heute")
        XCTAssertEqual(app.buttons["seed-tasks"].label, "Aufgaben, 4 offen")
        XCTAssertEqual(app.buttons["seed-occasions"].label, "Anlässe, Oma in 4 Tagen")
        let shopping = NSPredicate(format: "label == 'Einkauf, 3 offen'")
        expectation(for: shopping, evaluatedWith: app.buttons["seed-lists"])
        waitForExpectations(timeout: 5)
    }

    func testTheSeedOfTheShoppingListOpensThatListEvenIfAnotherOneWasOpen() {
        let app = launch()
        app.buttons["tab-lists"].tap()
        let long = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Lange Liste'")).firstMatch
        XCTAssertTrue(long.waitForExistence(timeout: 5))
        long.tap()
        XCTAssertTrue(app.staticTexts["Eintrag 01"].waitForExistence(timeout: 5))
        app.buttons["tab-start"].tap()
        XCTAssertTrue(app.buttons["seed-lists"].waitForExistence(timeout: 5))
        app.buttons["seed-lists"].tap()
        XCTAssertTrue(app.staticTexts["Mehl"].waitForExistence(timeout: 5), "the shopping list is open")
        XCTAssertFalse(app.staticTexts["Eintrag 01"].exists)
        app.backButton.tap()
        XCTAssertTrue(app.textFields["lists-input"].waitForExistence(timeout: 5), "back leads to all lists")
    }

    func testTheSeedOfTheOccasionsOpensThemWithTheWayBackToMehr() {
        let app = launch()
        app.buttons["seed-occasions"].tap()
        XCTAssertTrue(app.collectionViews["screen-occasions"].waitForExistence(timeout: 5))
        app.backButton.tap()
        XCTAssertTrue(app.collectionViews["screen-more"].waitForExistence(timeout: 5))
    }

    // MARK: The bell

    func testTheBellIsOnTheLevelOfTheWayBack() {
        let app = launch()
        app.buttons["seed-occasions"].tap()
        XCTAssertTrue(app.collectionViews["screen-occasions"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["bell-button"].frame.midY, app.backButton.frame.midY, accuracy: 2)
    }
}
