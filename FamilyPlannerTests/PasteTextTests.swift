import XCTest
@testable import FamilyPlanner

/// "I copy a message from the parents' group, tap the button in the bell, and a suggestion appears."
@MainActor
final class PasteTextTests: XCTestCase {
    private func model(_ source: DemoDataSource) -> InboxViewModel {
        InboxViewModel(source: source)
    }

    func testACopiedMessageIsSentAndTheSuggestionAppears() async {
        let source = DemoDataSource()
        let inbox = model(source)
        await inbox.load()
        let before = inbox.count
        await inbox.suggest(fromText: "  Friday is sports day, please bring kit  ")
        let sent = await source.submittedTexts
        XCTAssertEqual(sent, ["Friday is sports day, please bring kit"])
        XCTAssertEqual(inbox.count, before + 1)
        XCTAssertNil(inbox.pasteMessage)
        XCTAssertFalse(inbox.isReadingText)
    }

    func testAnEmptyClipboardSaysWhatToDoAndSendsNothing() async {
        let source = DemoDataSource()
        let inbox = model(source)
        await inbox.suggest(fromText: nil)
        await inbox.suggest(fromText: "   \n ")
        let sent = await source.submittedTexts
        XCTAssertEqual(sent, [])
        XCTAssertEqual(
            inbox.pasteMessage,
            "Die Zwischenablage ist leer. Kopiere zuerst eine Nachricht, zum Beispiel in WhatsApp."
        )
    }

    func testATextWithNothingToDoSaysSo() async {
        let source = DemoDataSource()
        await source.setTextOutcome(.nothingToDo)
        let inbox = model(source)
        await inbox.suggest(fromText: "Thanks everyone!")
        XCTAssertEqual(inbox.pasteMessage, "In dem Text steht keine Aufgabe und kein Termin.")
    }

    func testAFailureAsksToTryAgain() async {
        let source = DemoDataSource()
        await source.setTextOutcome(.fails)
        let inbox = model(source)
        await inbox.suggest(fromText: "Friday is sports day")
        XCTAssertEqual(inbox.pasteMessage, "Das hat nicht geklappt. Bitte gleich noch einmal versuchen.")
        XCTAssertFalse(inbox.isReadingText)
    }

    func testATooLongTextIsNotSent() async {
        let source = DemoDataSource()
        let inbox = model(source)
        await inbox.suggest(fromText: String(repeating: "a", count: InboxViewModel.maxTextCharacters + 1))
        let sent = await source.submittedTexts
        XCTAssertEqual(sent, [])
        XCTAssertEqual(
            inbox.pasteMessage,
            "Der Text ist zu lang (mehr als 4000 Zeichen). Kopiere nur die eine Nachricht."
        )
    }

    func testTheMessageGoesAwayOnTheNextTry() async {
        let source = DemoDataSource()
        let inbox = model(source)
        await inbox.suggest(fromText: nil)
        XCTAssertNotNil(inbox.pasteMessage)
        await inbox.suggest(fromText: "Friday is sports day")
        XCTAssertNil(inbox.pasteMessage)
    }

    func testASuggestionFromTextHasNoMailToOpen() async {
        let source = DemoDataSource()
        let inbox = model(source)
        await inbox.suggest(fromText: "Friday is sports day")
        let pasted = inbox.suggestions.first { $0.sender == InboxSuggestion.pastedTextSender }
        XCTAssertNotNil(pasted)
        XCTAssertNil(pasted?.link)
    }
}
