import XCTest
@testable import FamilyPlanner

/// "When the app is set to English, nothing on the start page, in the lists, forms and messages is still German;
/// in German everything reads exactly as before."
private struct NoAuthBackend: AuthBackend {
    func restoreSession() async -> Bool { false }
    func signIn(email: String, password: String) async throws {}
    func signOut() async {}
}

@MainActor
final class GermanLeftoversLanguageTests: XCTestCase {
    override func tearDown() {
        LanguageManager.shared.language = .de
        super.tearDown()
    }

    private var wednesday: Date {
        var parts = DateComponents()
        parts.year = 2026; parts.month = 12; parts.day = 23; parts.hour = 12
        return Calendar(identifier: .gregorian).date(from: parts) ?? Date()
    }

    func testTheDateOnTheStartPageFollowsTheLanguage() {
        XCTAssertEqual(HomeCard.dateTitle(for: wednesday), "Mittwoch, 23. Dezember 2026")
        LanguageManager.shared.language = .en
        XCTAssertEqual(HomeCard.dateTitle(for: wednesday), "Wednesday, December 23, 2026")
    }

    func testTheTaskFilterNamesFollowTheLanguage() {
        XCTAssertEqual(TaskFilter.everyone.title, "Alle")
        XCTAssertEqual(TaskFilter.nobody.title, "Niemand")
        LanguageManager.shared.language = .en
        XCTAssertEqual(TaskFilter.everyone.title, "All")
        XCTAssertEqual(TaskFilter.nobody.title, "Nobody")
        XCTAssertEqual(TaskFilter.person("Sam").title, "Sam")
    }

    func testTheQuickDaysFollowTheLanguage() {
        XCTAssertEqual(ItemForm.quickDays(today: wednesday).map(\.title), ["Heute", "Morgen"])
        LanguageManager.shared.language = .en
        XCTAssertEqual(ItemForm.quickDays(today: wednesday).map(\.title), ["Today", "Tomorrow"])
    }

    func testAnEmptyClipboardMessageIsEnglishInEnglish() async {
        LanguageManager.shared.language = .en
        let inbox = InboxViewModel(source: DemoDataSource())
        await inbox.suggest(fromText: nil)
        XCTAssertEqual(inbox.pasteMessage, "The clipboard is empty. Copy a message first, for example in WhatsApp.")
    }

    func testATooLongTextMessageIsEnglishInEnglish() async {
        LanguageManager.shared.language = .en
        let inbox = InboxViewModel(source: DemoDataSource())
        await inbox.suggest(fromText: String(repeating: "a", count: InboxViewModel.maxTextCharacters + 1))
        XCTAssertTrue(inbox.pasteMessage?.hasPrefix("The text is too long") == true, inbox.pasteMessage ?? "nil")
        XCTAssertTrue(inbox.pasteMessage?.hasSuffix("Copy just the one message.") == true)
    }

    func testSigningInWithoutEntriesIsEnglishInEnglish() async {
        LanguageManager.shared.language = .en
        let auth = AuthModel(backend: NoAuthBackend())
        await auth.signIn(email: " ", password: "")
        XCTAssertEqual(auth.errorMessage, "Please enter your e-mail and password.")
        XCTAssertNotEqual(auth.state, AuthModel.State.signedIn)
    }
}
