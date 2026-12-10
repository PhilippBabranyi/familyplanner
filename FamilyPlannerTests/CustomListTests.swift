import XCTest
@testable import FamilyPlanner

final class CustomListTests: XCTestCase {
    private func item(
        _ name: String, section: String = "", done: Bool = false, assignee: String? = nil
    ) -> CustomListItem {
        CustomListItem(
            id: name, name: name, quantity: "2", note: "dünn", section: section, assigneeId: assignee, isDone: done
        )
    }

    func testItemsWithoutHeadingComeFirstThenHeadingsInOrderOfCreation() {
        let content = CustomListContent(items: [
            item("Charger", section: "Technik"), item("Passport"),
            item("Shirts", section: "Kleidung"), item("Adapter", section: "Technik")
        ])
        XCTAssertEqual(content.sections.map(\.title), ["Allgemein", "Technik", "Kleidung"])
        XCTAssertEqual(content.sections[1].items.map(\.name), ["Charger", "Adapter"])
    }

    func testFinishedItemsSinkToTheBottomOfTheirSection() {
        let content = CustomListContent(items: [item("A", done: true), item("B"), item("C")])
        XCTAssertEqual(content.sections[0].items.map(\.name), ["B", "C", "A"])
    }

    func testProgressCountsTheTickedItems() {
        let content = CustomListContent(items: [item("A", done: true), item("B"), item("C", done: true)])
        XCTAssertEqual(content.progressText, "2 von 3 erledigt")
        XCTAssertNil(CustomListContent(items: []).progressText, "an empty list shows no progress")
    }

    func testAnItemWithoutNameIsRejectedAndTextsAreTrimmed() {
        XCTAssertNil(CustomListItemDraft(name: "   ").cleaned)
        let cleaned = CustomListItemDraft(name: " Sunscreen ", quantity: " 2 ", section: " Pharmacy ").cleaned
        XCTAssertEqual(cleaned?.name, "Sunscreen")
        XCTAssertEqual(cleaned?.quantity, "2")
        XCTAssertEqual(cleaned?.section, "Pharmacy")
    }

    func testACopyKeepsEverythingButTheTicks() {
        let content = CustomListContent(items: [
            item("Shirts", section: "Kleidung", done: true, assignee: "alex"), item("Charger", section: "Technik")
        ])
        let copy = content.templateCopy
        XCTAssertEqual(copy.map(\.name), ["Shirts", "Charger"])
        XCTAssertEqual(copy[0].section, "Kleidung")
        XCTAssertEqual(copy[0].quantity, "2")
        XCTAssertEqual(copy[0].note, "dünn")
        XCTAssertEqual(copy[0].assigneeId, "alex")
    }

    func testTheSectionsOfAListAreOfferedAgain() {
        let content = CustomListContent(items: [
            item("A", section: "Technik"), item("B"), item("C", section: "Technik"), item("D", section: "Kleidung")
        ])
        XCTAssertEqual(content.sectionTitles, ["Technik", "Kleidung"])
    }
}
