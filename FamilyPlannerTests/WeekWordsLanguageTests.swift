import XCTest
@testable import FamilyPlanner

/// The week's shared words — who picks up / drops off, and "takes place" / "cancelled" — are bilingual.
final class WeekWordsLanguageTests: XCTestCase {
    override func tearDown() {
        LanguageManager.shared.language = .de
        super.tearDown()
    }

    func testPickupAndDropoffQuestionsAreBilingual() {
        let pickup = DayWay(direction: .pickup, day: "2026-11-24", child: nil)
        let dropoff = DayWay(direction: .dropoff, day: "2026-11-24", child: nil)
        LanguageManager.shared.language = .de
        XCTAssertEqual(pickup.question, "Wer holt ab?")
        XCTAssertEqual(dropoff.question, "Wer bringt weg?")
        LanguageManager.shared.language = .en
        XCTAssertEqual(pickup.question, "Who picks up?")
        XCTAssertEqual(dropoff.question, "Who drops off?")
    }

    func testEntryWordsAreBilingual() {
        LanguageManager.shared.language = .de
        XCTAssertEqual(EntryWords.cancelled, "Fällt aus")
        XCTAssertEqual(EntryWords.takesPlace, "Findet statt")
        LanguageManager.shared.language = .en
        XCTAssertEqual(EntryWords.cancelled, "Cancelled")
        XCTAssertEqual(EntryWords.takesPlace, "Takes place")
    }
}
