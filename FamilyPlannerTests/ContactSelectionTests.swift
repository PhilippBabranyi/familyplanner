import XCTest
@testable import FamilyPlanner

/// "Alle wählen" / "Keine" and the search field of the contacts import (with hundreds of contacts).
final class ContactSelectionTests: XCTestCase {
    private func contact(_ name: String, _ day: Int = 1) -> ContactBirthday {
        ContactBirthday(name: name, month: 1, day: day, year: nil)
    }

    private var all: [ContactBirthday] {
        [contact("Anna Test", 1), contact("Jörg Muster", 2), contact("Clara Beispiel", 3), contact("Anneliese Test", 4)]
    }

    func testNoSearchTextShowsEveryone() {
        XCTAssertEqual(ContactImport.filter(all, matching: "").count, 4)
        XCTAssertEqual(ContactImport.filter(all, matching: "   ").count, 4)
    }

    func testTheSearchFindsPartsOfANameInAnyCase() {
        XCTAssertEqual(ContactImport.filter(all, matching: "ann").map(\.name), ["Anna Test", "Anneliese Test"])
        XCTAssertEqual(ContactImport.filter(all, matching: "CLARA").map(\.name), ["Clara Beispiel"])
    }

    func testTheSearchIgnoresAccents() {
        XCTAssertEqual(ContactImport.filter(all, matching: "jorg").map(\.name), ["Jörg Muster"])
        XCTAssertEqual(ContactImport.filter(all, matching: "Jörg").map(\.name), ["Jörg Muster"])
    }

    func testSeveralWordsMustAllMatchInAnyOrder() {
        XCTAssertEqual(ContactImport.filter(all, matching: "test anna").map(\.name), ["Anna Test"])
        XCTAssertTrue(ContactImport.filter(all, matching: "anna muster").isEmpty)
    }

    func testNothingFoundGivesAnEmptyList() {
        XCTAssertTrue(ContactImport.filter(all, matching: "xyz").isEmpty)
    }

    func testSelectingAllTicksEveryShownContact() {
        let picked = ContactImport.setting([], to: true, for: all)
        XCTAssertEqual(picked, Set(all.map(\.id)))
    }

    func testSelectingNoneUntickEveryShownContact() {
        let picked = ContactImport.setting(Set(all.map(\.id)), to: false, for: all)
        XCTAssertTrue(picked.isEmpty)
    }

    func testTheButtonsOnlyTouchTheFoundContactsDuringASearch() {
        let everyone = Set(all.map(\.id))
        let found = ContactImport.filter(all, matching: "ann")
        let afterNone = ContactImport.setting(everyone, to: false, for: found)
        XCTAssertEqual(afterNone, Set([all[1].id, all[2].id]), "Jörg and Clara stay ticked")
        let afterAll = ContactImport.setting([all[1].id], to: true, for: found)
        XCTAssertEqual(afterAll, Set([all[0].id, all[1].id, all[3].id]), "Clara stays unticked")
    }

    func testTickingTwiceChangesNothing() {
        let once = ContactImport.setting([], to: true, for: all)
        XCTAssertEqual(ContactImport.setting(once, to: true, for: all), once)
    }
}
