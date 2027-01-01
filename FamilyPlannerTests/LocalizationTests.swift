import XCTest
@testable import FamilyPlanner

/// The language foundation: default German, a remembered per-device choice, and texts that follow the language.
final class LocalizationTests: XCTestCase {
    override func tearDown() {
        // Leave the shared language at the German default so the order of tests cannot affect other suites.
        LanguageManager.shared.language = .de
        super.tearDown()
    }

    func testDefaultLanguageIsGermanWhenNothingStored() {
        let suite = "familyplanner.tests.language.default"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        XCTAssertEqual(LanguageManager(defaults: defaults).language, .de)
        defaults.removePersistentDomain(forName: suite)
    }

    func testTrPicksTheCurrentLanguage() {
        LanguageManager.shared.language = .de
        XCTAssertEqual(tr("Hallo", "Hello"), "Hallo")
        LanguageManager.shared.language = .en
        XCTAssertEqual(tr("Hallo", "Hello"), "Hello")
    }

    func testRouteTitleIsBilingual() {
        LanguageManager.shared.language = .de
        XCTAssertEqual(Route.week.title, "Woche")
        XCTAssertEqual(Route.tasks.title, "Aufgaben")
        LanguageManager.shared.language = .en
        XCTAssertEqual(Route.week.title, "Week")
        XCTAssertEqual(Route.tasks.title, "Tasks")
    }

    func testEmptyTextsFollowTheLanguage() {
        LanguageManager.shared.language = .de
        XCTAssertEqual(EmptyTexts.emptyDay, "Nichts eingetragen")
        LanguageManager.shared.language = .en
        XCTAssertEqual(EmptyTexts.emptyDay, "Nothing scheduled")
    }

    func testLanguageIsRememberedPerDevice() {
        let suite = "familyplanner.tests.language.persist"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)

        let first = LanguageManager(defaults: defaults)
        XCTAssertEqual(first.language, .de, "with nothing stored the default is German")
        first.language = .en

        let second = LanguageManager(defaults: defaults)
        XCTAssertEqual(second.language, .en, "a fresh launch reads the stored choice")

        defaults.removePersistentDomain(forName: suite)
    }

    func testLocaleAndShortLabelMatchLanguage() {
        XCTAssertEqual(AppLanguage.de.locale.identifier, "de_DE")
        XCTAssertEqual(AppLanguage.en.locale.identifier, "en_US")
        XCTAssertEqual(AppLanguage.de.short, "DE")
        XCTAssertEqual(AppLanguage.en.short, "EN")
    }
}
