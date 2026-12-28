import XCTest

/// "The names in the menu are always there and nothing moves. The plus sits next to the menu on every page, always at
/// the same place." (Design check, package 1.)
final class BottomBarUITests: XCTestCase {
    private let tabs = ["start", "week", "tasks", "lists", "more"]
    private let names = ["start": "Home", "week": "Woche", "tasks": "Aufgaben", "lists": "Listen", "more": "Mehr"]
    /// The plus of each page: Tasks and Listen add their own kind of thing, the other pages open the menu.
    private let plusIds = [
        "start": "add-item", "week": "add-item", "tasks": "add-task", "lists": "add-list", "more": "add-item"
    ]

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(seed: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = seed ? ["-uitesting", "-seed-long-lists"] : ["-uitesting"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-start"].waitForExistence(timeout: 10))
        return app
    }

    /// Whatever the system makes of it: a plain button or the button of a menu.
    private func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    func testTheMenuNamesEveryPageAndItsIconsNeverMove() {
        let app = launch()
        let places = tabs.map { app.buttons["tab-\($0)"].frame.midX }
        for tab in tabs {
            app.buttons["tab-\(tab)"].tap()
            for (index, other) in tabs.enumerated() {
                let button = app.buttons["tab-\(other)"]
                XCTAssertEqual(button.label, names[other], "every page has its name in the menu")
                XCTAssertEqual(button.frame.midX, places[index], accuracy: 1, "\(other) moved when \(tab) was opened")
            }
        }
    }

    func testThePlusSitsBesideTheMenuAtTheSamePlaceOnEveryPage() {
        let app = launch()
        var first: CGRect?
        for tab in tabs {
            app.buttons["tab-\(tab)"].tap()
            let plus = element(plusIds[tab] ?? "", in: app)
            XCTAssertTrue(plus.waitForExistence(timeout: 5), "no plus on \(tab)")
            let last = app.buttons["tab-more"].frame
            XCTAssertGreaterThanOrEqual(plus.frame.minX, last.maxX, "the plus is to the right of the menu")
            XCTAssertEqual(plus.frame.midY, last.midY, accuracy: 2, "the plus is on the level of the menu")
            XCTAssertTrue(plus.isHittable)
            let place = first ?? plus.frame
            XCTAssertEqual(plus.frame.midX, place.midX, accuracy: 1, "the plus moved on \(tab)")
            first = place
        }
    }

    func testThePlusOnHomeAddsATask() {
        let app = launch()
        element("add-item", in: app).tap()
        XCTAssertTrue(app.buttons["Termin"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Urlaub / Abwesenheit"].exists)
        app.buttons["Aufgabe"].tap()
        let title = app.textFields["task-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap()
        title.typeText("Fahrrad reparieren")
        app.buttons["task-save"].tap()
        app.buttons["tab-tasks"].tap()
        XCTAssertTrue(app.staticTexts["Fahrrad reparieren"].waitForExistence(timeout: 5))
    }

    func testThePlusOnHomeOpensANewAppointment() {
        let app = launch()
        element("add-item", in: app).tap()
        XCTAssertTrue(app.buttons["Termin"].waitForExistence(timeout: 5))
        app.buttons["Termin"].tap()
        XCTAssertTrue(app.textFields["item-title"].waitForExistence(timeout: 5))
    }

    func testThePlusOnListenPutsTheCursorIntoTheNameOfANewList() {
        let app = launch(seed: true)
        app.buttons["tab-lists"].tap()
        XCTAssertTrue(app.textFields["lists-input"].waitForExistence(timeout: 5))
        // Also from further down, where the field has left the screen.
        app.swipeUp()
        element("add-list", in: app).tap()
        let input = app.textFields["lists-input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        expectation(for: NSPredicate(format: "hasKeyboardFocus == true"), evaluatedWith: input)
        waitForExpectations(timeout: 5)
    }

    func testNothingLeadsToAPageThatDoesNotExistYet() {
        let app = launch()
        for tab in tabs {
            app.buttons["tab-\(tab)"].tap()
            XCTAssertTrue(app.buttons["bell-button"].waitForExistence(timeout: 5))
            XCTAssertFalse(app.buttons["search-button"].exists, "the magnifier only opened a placeholder")
        }
        let announcement = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'folgen'")).firstMatch
        XCTAssertFalse(announcement.exists, "Mehr only shows what is there")
    }

    func testSigningOutAsksFirst() {
        let app = launch()
        app.buttons["tab-more"].tap()
        XCTAssertTrue(app.buttons["sign-out"].waitForExistence(timeout: 5))
        app.buttons["sign-out"].tap()
        let question = app.alerts["Abmelden?"]
        XCTAssertTrue(question.waitForExistence(timeout: 5), "one tap must not sign anybody out")
        question.buttons["Abbrechen"].tap()
        XCTAssertTrue(app.collectionViews["screen-more"].waitForExistence(timeout: 5), "still signed in")
        app.buttons["sign-out"].tap()
        XCTAssertTrue(question.waitForExistence(timeout: 5))
        question.buttons["Abmelden"].tap()
        XCTAssertTrue(app.buttons["login-submit"].waitForExistence(timeout: 5))
    }

    func testTheButtonsOfTheWeekAreBigEnoughForAFinger() {
        let app = launch()
        app.buttons["tab-week"].tap()
        XCTAssertTrue(app.buttons["day-Do"].waitForExistence(timeout: 5))
        app.buttons["day-Do"].tap()
        XCTAssertTrue(element("pickup-driver", in: app).waitForExistence(timeout: 5))
        let ids = [
            "week-previous", "week-today", "week-next", "open-dropoffs", "open-pickups", "week-cash-toggle",
            "pickup-driver", "pickup-override"
        ]
        for id in ids {
            let frame = element(id, in: app).frame
            // Apple's smallest size for something to tap is 44 by 44 points.
            XCTAssertGreaterThanOrEqual(frame.height, 43.5, "\(id) is too low")
            XCTAssertGreaterThanOrEqual(frame.width, 43.5, "\(id) is too narrow")
        }
    }
}
