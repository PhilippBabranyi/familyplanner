import XCTest
@testable import FamilyPlanner

/// The list kinds and the occasion order read in the chosen language.
final class ListOccasionLanguageTests: XCTestCase {
    override func tearDown() {
        LanguageManager.shared.language = .de
        super.tearDown()
    }

    func testListKindTitlesAreBilingual() {
        LanguageManager.shared.language = .de
        XCTAssertEqual(CustomListKind.shopping.title, "Einkauf")
        XCTAssertEqual(CustomListKind.packing.title, "Packliste")
        LanguageManager.shared.language = .en
        XCTAssertEqual(CustomListKind.shopping.title, "Shopping")
        XCTAssertEqual(CustomListKind.packing.title, "Packing")
    }

    func testOccasionOrderTitlesAreBilingual() {
        LanguageManager.shared.language = .de
        XCTAssertEqual(OccasionOrder.nextFirst.title, "Nächste zuerst")
        LanguageManager.shared.language = .en
        XCTAssertEqual(OccasionOrder.nextFirst.title, "Next first")
        XCTAssertEqual(OccasionOrder.alphabetical.title, "A to Z")
    }
}
