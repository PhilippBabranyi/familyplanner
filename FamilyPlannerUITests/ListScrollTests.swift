import XCTest

/// "When I come back from editing an entry of a list, the list does not scroll anymore."
final class ListScrollTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testTheListStillScrollsAfterAnEntryWasEdited() {
        let app = XCUIApplication()
        // The long list comes ready-made: typing in 20 entries took minutes.
        app.launchArguments = ["-uitesting", "-seed-long-lists"]
        app.launch()

        XCTAssertTrue(app.buttons["tab-lists"].waitForExistence(timeout: 10))
        app.buttons["tab-lists"].tap()
        let match = NSPredicate(format: "label BEGINSWITH 'Lange Liste'")
        let row = app.descendants(matching: .any).matching(match).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        let names = (1...20).map { "Eintrag \(String(format: "%02d", $0))" }
        XCTAssertTrue(app.staticTexts[names[0]].waitForExistence(timeout: 5))

        // Edit the first entry and come back.
        app.staticTexts[names[0]].tap()
        XCTAssertTrue(app.textFields["list-form-name"].waitForExistence(timeout: 5))
        app.buttons["list-form-save"].tap()
        let first = app.staticTexts[names[0]]
        XCTAssertTrue(first.waitForExistence(timeout: 5))

        let before = first.frame.minY
        // A native list drops the rows that left the screen, so a moved entry may be gone altogether. The scrolling
        // takes a moment to settle on a slow machine, so look for a while and swipe a second time if needed.
        func hasMoved() -> Bool { !first.exists || first.frame.minY < before - 100 }
        app.swipeUp()
        var moved = false
        for attempt in 0..<8 where !moved {
            moved = hasMoved()
            if !moved { Thread.sleep(forTimeInterval: 0.5) }
            if !moved && attempt == 3 { app.swipeUp() }
        }
        XCTAssertTrue(moved, "the list has to move when the finger swipes up")
    }
}
