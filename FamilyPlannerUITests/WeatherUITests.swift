import XCTest

/// "I want to see the weather on the start page and in the week." (The demo has fixed weather: 4° to 8°, rain from 14.)
final class WeatherUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// The weather text is found by its words: a container's identifier hides the one of the text inside it.
    private func weatherText(in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "4° bis 8°")).firstMatch
    }

    func testStartPageShowsTodaysWeather() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"]
        app.launch()
        let line = weatherText(in: app)
        XCTAssertTrue(line.waitForExistence(timeout: 8))
        XCTAssertTrue(line.label.contains("4° bis 8°"))
        XCTAssertTrue(line.label.contains("Regen ab 14 Uhr"))
    }

    func testWeekShowsTheWeatherOfTheSelectedDay() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"]
        app.launch()
        app.buttons["tab-week"].tap()
        let card = weatherText(in: app)
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        XCTAssertTrue(card.label.contains("☔"))
    }
}
