import XCTest
@testable import FamilyPlanner

/// "While shopping I lose the overview": what is open stays on top, what is in the basket is folded away,
/// and every heading shows how much is open under it.
@MainActor
final class ListSectionsTests: XCTestCase {
    private func item(_ id: String, _ name: String, section: String = "", done: Bool = false) -> CustomListItem {
        CustomListItem(id: id, name: name, section: section, isDone: done)
    }

    // MARK: Open and done

    func testOnlyOpenItemsAreUnderTheHeadings() {
        let content = CustomListContent(items: [item("a", "Milch"), item("b", "Brot", done: true)])
        XCTAssertEqual(content.openSections.flatMap(\.items).map(\.name), ["Milch"])
    }

    func testTickedItemsAreCollectedAtTheBottom() {
        let content = CustomListContent(items: [
            item("a", "Milch", section: "Kühlregal", done: true), item("b", "Brot", done: true), item("c", "Eier")
        ])
        XCTAssertEqual(content.doneItems.map(\.name).sorted(), ["Brot", "Milch"])
    }

    func testAHeadingWithNothingOpenIsLeftOut() {
        let content = CustomListContent(items: [
            item("a", "Milch", section: "Kühlregal", done: true), item("b", "Äpfel", section: "Obst")
        ])
        XCTAssertEqual(content.openSections.map(\.title), ["Obst"])
    }

    func testTheHeadingsKeepTheirOrder() {
        let content = CustomListContent(items: [
            item("a", "Seife", section: "Haushalt"), item("b", "Milch"), item("c", "Äpfel", section: "Obst")
        ])
        XCTAssertEqual(content.openSections.map(\.title), [CustomListContent.generalTitle, "Haushalt", "Obst"])
    }

    func testAListWithoutTickedItemsHasNothingAtTheBottom() {
        XCTAssertTrue(CustomListContent(items: [item("a", "Milch")]).doneItems.isEmpty)
    }

    func testTheBottomHeadingIsCalledImKorbOnAShoppingListOnly() {
        XCTAssertEqual(CustomListKind.shopping.doneTitle, "Im Korb")
        XCTAssertEqual(CustomListKind.packing.doneTitle, "Erledigt")
    }

    // MARK: Folding

    func testHeadingsAreOpenAndTheBottomIsFoldedAtFirst() {
        let folding = ListFolding()
        XCTAssertFalse(folding.isCollapsed("Obst"))
        XCTAssertFalse(folding.showsDone)
    }

    func testATapFoldsAndUnfoldsAHeading() {
        var folding = ListFolding()
        folding.toggle("Obst")
        XCTAssertTrue(folding.isCollapsed("Obst"))
        XCTAssertFalse(folding.isCollapsed("Haushalt"), "only that heading")
        folding.toggle("Obst")
        XCTAssertFalse(folding.isCollapsed("Obst"))
    }

    func testATapShowsAndHidesTheTickedItems() {
        var folding = ListFolding()
        folding.toggleDone()
        XCTAssertTrue(folding.showsDone)
        folding.toggleDone()
        XCTAssertFalse(folding.showsDone)
    }

    // MARK: The heading of a new item

    func testShoppingItemsLandInTheGroupOfTheSupermarket() {
        XCTAssertEqual(ShoppingGroup.guess(for: "Tomaten"), .produce)
        XCTAssertEqual(ShoppingGroup.guess(for: "Äpfel"), .produce)
        XCTAssertEqual(ShoppingGroup.guess(for: "Mehl"), .baking)
        XCTAssertEqual(ShoppingGroup.guess(for: "Spülmittel"), .household)
    }

    func testCapitalsAndAmountsDoNotMatter() {
        XCTAssertEqual(ShoppingGroup.guess(for: "2 kg KARTOFFELN"), .produce)
    }

    func testBakingPaperIsNotFruitAndLemonJuiceIsNot() {
        XCTAssertEqual(ShoppingGroup.guess(for: "Backpapier"), .baking)
        XCTAssertEqual(ShoppingGroup.guess(for: "Zitronensaft"), .produce)
    }

    func testWhatIsUnknownGoesToSonstiges() {
        XCTAssertEqual(ShoppingGroup.guess(for: "Kaffee"), .other)
        XCTAssertEqual(ShoppingGroup.guess(for: ""), .other)
    }

    func testANewShoppingItemGetsItsHeadingAutomatically() async throws {
        let demo = DemoDataSource()
        let list = try await demo.createList(name: "Einkauf", kind: .shopping)
        let model = ListsViewModel(source: demo)
        await model.open(list)
        await model.add(CustomListItemDraft(name: "Tomaten"), to: list)
        XCTAssertEqual(model.content.items.first?.section, "Obst & Gemüse")
    }

    func testAChosenHeadingIsKept() async throws {
        let demo = DemoDataSource()
        let list = try await demo.createList(name: "Einkauf", kind: .shopping)
        let model = ListsViewModel(source: demo)
        await model.open(list)
        await model.add(CustomListItemDraft(name: "Tomaten", section: "Italien"), to: list)
        XCTAssertEqual(model.content.items.first?.section, "Italien")
    }

    func testOtherKindsOfListGetNoHeading() async throws {
        let demo = DemoDataSource()
        let list = try await demo.createList(name: "Urlaub", kind: .packing)
        let model = ListsViewModel(source: demo)
        await model.open(list)
        await model.add(CustomListItemDraft(name: "Tomaten"), to: list)
        XCTAssertEqual(model.content.items.first?.section, "")
    }
}
