import XCTest

/// "The page is called Woche but shows one day, and on a school day the first appointment is hidden behind the menu."
/// Now the week is one list, and what is asked can be answered in the line. (Design check, package 4.)
final class WeekUITests: XCTestCase {
    private let pickup = "pickup-KIM-2026-11-24"

    override func setUp() {
        continueAfterFailure = false
    }

    /// The fullest day of the demo: drop-off, open pickup, cash, weather, two tasks and four appointments.
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting", "-seed-full-day"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-week"].waitForExistence(timeout: 10))
        app.buttons["tab-week"].tap()
        XCTAssertTrue(app.buttons["entry-tue-dentist"].waitForExistence(timeout: 5))
        return app
    }

    private func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func wait(for element: XCUIElement, toMatch format: String, _ text: String) {
        expectation(for: NSPredicate(format: format, text), evaluatedWith: element)
        waitForExpectations(timeout: 5)
    }

    // MARK: One list

    func testOnTheFullestDayTheEntriesAreSeenWithoutScrolling() {
        let app = launch()
        let first = app.buttons["entry-dropoff-KIM-2026-11-24"]
        XCTAssertTrue(first.isHittable, "the day begins with the way to school")
        XCTAssertTrue(app.staticTexts["heading-Di"].isHittable)
        let menu = app.buttons["tab-week"].frame.minY
        let ids = ["dropoff-KIM-2026-11-24", "form", "tue-dentist", "tue-cake", pickup, "tue-helper"]
        for id in ids {
            let entry = app.buttons["entry-\(id)"]
            XCTAssertTrue(entry.exists, "\(id) is missing")
            XCTAssertLessThan(entry.frame.maxY, menu, "\(id) lies behind the menu")
        }
        capture("02b-week-full-day")
    }

    func testTheWholeWeekIsOneListAndTheStripFollowsTheFinger() {
        let app = launch()
        XCTAssertTrue(app.buttons["day-Di"].isSelected, "the page begins with today")
        for _ in 0..<4 where !app.buttons["entry-fri-piano"].isHittable { app.swipeUp() }
        XCTAssertTrue(app.buttons["entry-fri-piano"].isHittable, "Friday comes without choosing a day")
        XCTAssertFalse(app.buttons["day-Di"].isSelected, "the strip marks the day that is seen now")
    }

    func testTheStripJumpsToADayAndStaysInView() {
        let app = launch()
        app.buttons["day-Fr"].tap()
        XCTAssertTrue(app.buttons["entry-fri-piano"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["day-Fr"].isSelected)
        XCTAssertTrue(app.buttons["day-Mo"].isHittable, "the strip does not scroll away")
        app.buttons["day-Mo"].tap()
        XCTAssertTrue(app.buttons["entry-mon-tax"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["day-Mo"].isSelected)
    }

    func testAnotherWeekOffersTheWayBackToToday() {
        let app = launch()
        XCTAssertFalse(app.buttons["week-today"].exists, "this is the week of today")
        app.buttons["week-next"].tap()
        XCTAssertTrue(app.staticTexts["Nächste Woche"].waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(app.buttons["week-today"].frame.height, 43.5)
        app.buttons["week-today"].tap()
        XCTAssertTrue(app.staticTexts["Diese Woche"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["entry-tue-dentist"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["entry-tue-dentist"].isHittable)
    }

    // MARK: Decide in the line

    func testAPersonCanBeChosenInTheLineAndTheQuestionMarkIsGone() {
        let app = launch()
        XCTAssertTrue(app.buttons["day-Di"].label.contains("Wer holt ab?"), "the strip says that somebody is missing")
        element("ask-\(pickup)", in: app).tap()
        XCTAssertTrue(app.buttons["Alex"].waitForExistence(timeout: 5))
        app.buttons["Alex"].tap()
        wait(for: app.buttons["entry-\(pickup)"], toMatch: "label CONTAINS %@", "Alex")
        XCTAssertFalse(element("ask-\(pickup)", in: app).exists)
        XCTAssertFalse(app.buttons["day-Di"].label.contains("Wer holt ab?"))
    }

    func testATapOnThePickupOpensEverythingForThisDay() {
        let app = launch()
        app.buttons["entry-\(pickup)"].tap()
        XCTAssertTrue(app.buttons["way-person-Sam"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.switches["way-cancelled"].exists)
        capture("02c-pickup-sheet")
        app.buttons["way-person-Sam"].tap()
        app.buttons["way-save"].tap()
        wait(for: app.buttons["entry-\(pickup)"], toMatch: "label CONTAINS %@", "Sam")
    }

    func testTheSheetLeadsToTheTimesOfEveryWeek() {
        let app = launch()
        app.buttons["entry-\(pickup)"].tap()
        let rules = app.buttons["way-rules"]
        XCTAssertTrue(app.buttons["way-save"].waitForExistence(timeout: 5))
        for _ in 0..<3 where !rules.isHittable { app.swipeUp() }
        rules.tap()
        XCTAssertTrue(app.buttons["pickup-save"].waitForExistence(timeout: 5))
    }

    // MARK: The circle and the swipe

    func testTheCircleInTheWeekFinishesTheTaskAndTakesItBack() {
        let app = launch()
        app.buttons["tick-form"].tap()
        wait(for: app.buttons["tick-form"], toMatch: "label ENDSWITH %@", "wieder öffnen")
        app.buttons["tab-tasks"].tap()
        XCTAssertTrue(app.collectionViews["screen-tasks"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["entry-form"].exists, "done, so it is not listed as running")
        app.buttons["tab-week"].tap()
        XCTAssertTrue(app.buttons["tick-form"].waitForExistence(timeout: 5))
        app.buttons["tick-form"].tap()
        wait(for: app.buttons["tick-form"], toMatch: "label ENDSWITH %@", "abhaken")
    }

    func testSwipingOffersThatAnAppointmentDoesNotTakePlace() {
        let app = launch()
        let dentist = app.buttons["entry-tue-dentist"]
        dentist.swipeLeft()
        XCTAssertTrue(app.buttons["Löschen"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["Fällt aus"].firstMatch.tap()
        wait(for: dentist, toMatch: "label CONTAINS %@", "Fällt aus")
        dentist.swipeLeft()
        XCTAssertTrue(app.buttons["Findet statt"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["Findet statt"].firstMatch.tap()
        wait(for: dentist, toMatch: "NOT (label CONTAINS %@)", "Fällt aus")
    }

    func testSwipingOffersThatThePickupDoesNotTakePlace() {
        let app = launch()
        let line = app.buttons["entry-\(pickup)"]
        line.swipeLeft()
        XCTAssertTrue(app.buttons["Fällt aus"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Löschen"].firstMatch.exists, "it comes from the weekly times")
        app.buttons["Fällt aus"].firstMatch.tap()
        wait(for: line, toMatch: "label CONTAINS %@", "Fällt aus")
        XCTAssertFalse(element("ask-\(pickup)", in: app).exists, "nobody is asked anymore")
    }

    func testATaskCanBeSwipedAwayInTheWeekAsWell() {
        let app = launch()
        app.buttons["entry-form"].swipeLeft()
        XCTAssertTrue(app.buttons["Löschen"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["Löschen"].firstMatch.tap()
        XCTAssertTrue(app.buttons["entry-form"].waitForNonExistence(timeout: 5), "gone at once, without a question")
        app.buttons["undo-button"].tap()
        // It is a new entry with the same details; in the week the time is said first.
        let back = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH 'entry-' AND label CONTAINS 'Formular abgeben'"
        )).firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5), "and back again")
    }

    // MARK: The names of the pages

    func testTheNameOfEveryPageIsOnTheLevelOfTheBell() {
        let app = launch()
        for (tab, name) in [("week", "Diese Woche"), ("tasks", "Aufgaben"), ("lists", "Listen"), ("more", "Mehr")] {
            app.buttons["tab-\(tab)"].tap()
            // The menu has the same word, so the one at the top is taken. Its width says nothing: in a list it is
            // reported as wide as the row.
            let titles = app.staticTexts.matching(NSPredicate(format: "label == %@", name))
            XCTAssertTrue(titles.firstMatch.waitForExistence(timeout: 5))
            let top = titles.allElementsBoundByIndex.map(\.frame).min { $0.minY < $1.minY } ?? .zero
            let bell = app.buttons["bell-button"].frame
            XCTAssertEqual(top.midY, bell.midY, accuracy: 2, "\(name) is not on the level of the bell")
            XCTAssertTrue(app.buttons["bell-button"].isHittable, "\(name) lies on the bell")
        }
    }
}
