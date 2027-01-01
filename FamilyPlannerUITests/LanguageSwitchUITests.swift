import XCTest

/// "I switch the app to English at the top of the Home screen, and the screens come up in English; switching back
/// brings German again." (Bilingual feature, 2027-01-01.)
final class LanguageSwitchUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-start"].waitForExistence(timeout: 10))
        return app
    }

    func testSwitchingLanguageTranslatesTheTasksScreen() {
        let app = launch()

        // German is the default: the Tasks screen shows its German title.
        app.buttons["tab-tasks"].tap()
        _ = app.pageTitle("Aufgaben")

        // Switch to English on the Home screen; the Tasks title follows.
        app.buttons["tab-start"].tap()
        let english = app.buttons["language-en"]
        XCTAssertTrue(english.waitForExistence(timeout: 5), "the language switch is at the top of the Home screen")
        english.tap()
        XCTAssertTrue(app.buttons["tab-tasks"].waitForExistence(timeout: 5))
        app.buttons["tab-tasks"].tap()
        _ = app.pageTitle("Tasks")

        // Switch back to German, and the title switches back too.
        app.buttons["tab-start"].tap()
        app.buttons["language-de"].tap()
        XCTAssertTrue(app.buttons["tab-tasks"].waitForExistence(timeout: 5))
        app.buttons["tab-tasks"].tap()
        _ = app.pageTitle("Aufgaben")
    }
}
