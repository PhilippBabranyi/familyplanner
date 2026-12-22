import XCTest
@testable import FamilyPlanner

/// "I want to move things in the list: to another heading, and into the order of the shop."
@MainActor
final class ListReorderTests: XCTestCase {
    private func item(_ id: String, section: String = "", done: Bool = false) -> CustomListItem {
        CustomListItem(id: id, name: id, section: section, isDone: done)
    }

    private func ids(_ items: [CustomListItem]) -> [String] { items.map(\.id) }

    // MARK: Dragging within a heading

    func testDraggingAnItemDownPutsItAfterTheOneItPassed() {
        let content = CustomListContent(items: [item("a"), item("b"), item("c")])
        XCTAssertEqual(ids(content.reordered(section: "Allgemein", from: IndexSet(integer: 0), to: 2)), ["b", "a", "c"])
    }

    func testDraggingAnItemToTheEnd() {
        let content = CustomListContent(items: [item("a"), item("b"), item("c")])
        XCTAssertEqual(ids(content.reordered(section: "Allgemein", from: IndexSet(integer: 0), to: 3)), ["b", "c", "a"])
    }

    func testDraggingAnItemUp() {
        let content = CustomListContent(items: [item("a"), item("b"), item("c")])
        XCTAssertEqual(ids(content.reordered(section: "Allgemein", from: IndexSet(integer: 2), to: 0)), ["c", "a", "b"])
    }

    func testOtherHeadingsStayWhereTheyAre() {
        let content = CustomListContent(items: [
            item("a", section: "Obst"), item("x", section: "Haushalt"), item("b", section: "Obst"),
            item("y", section: "Haushalt")
        ])
        let after = content.reordered(section: "Obst", from: IndexSet(integer: 1), to: 0)
        XCTAssertEqual(ids(after), ["b", "x", "a", "y"])
        XCTAssertEqual(after.filter { $0.section == "Haushalt" }.map(\.id), ["x", "y"])
    }

    func testTickedItemsKeepTheirPlace() {
        let content = CustomListContent(items: [item("a"), item("done", done: true), item("b")])
        let after = content.reordered(section: "Allgemein", from: IndexSet(integer: 0), to: 2)
        XCTAssertEqual(ids(after), ["b", "done", "a"])
    }

    func testDraggingNothingChangesNothing() {
        let content = CustomListContent(items: [item("a"), item("b")])
        XCTAssertEqual(ids(content.reordered(section: "Allgemein", from: IndexSet(), to: 1)), ["a", "b"])
        XCTAssertEqual(ids(content.reordered(section: "Allgemein", from: IndexSet(integer: 9), to: 0)), ["a", "b"])
    }

    // MARK: Moving to another heading

    func testAMovedItemIsAtTheEndOfTheOtherHeading() {
        let content = CustomListContent(items: [
            item("a", section: "Obst"), item("m", section: "Haushalt"), item("b", section: "Obst")
        ])
        let after = content.moving(itemId: "m", toSection: "Obst")
        XCTAssertEqual(ids(after), ["a", "b", "m"])
        XCTAssertEqual(after.last?.section, "Obst")
    }

    func testMovingToAnEmptyHeadingPutsTheItemAtTheEnd() {
        let content = CustomListContent(items: [item("a"), item("b")])
        let after = content.moving(itemId: "a", toSection: "Backen")
        XCTAssertEqual(ids(after), ["b", "a"])
        XCTAssertEqual(after.last?.section, "Backen")
    }

    func testMovingToAllgemeinTakesTheHeadingAway() {
        let content = CustomListContent(items: [item("a", section: "Obst"), item("b")])
        XCTAssertEqual(content.moving(itemId: "a", toSection: "Allgemein").first { $0.id == "a" }?.section, "")
    }

    func testMovingAnUnknownItemChangesNothing() {
        let content = CustomListContent(items: [item("a")])
        XCTAssertEqual(ids(content.moving(itemId: "zzz", toSection: "Obst")), ["a"])
    }

    // MARK: Saving

    private struct Fixture {
        let model: ListsViewModel
        let demo: DemoDataSource
        let list: CustomList
    }

    private func listWithThree() async throws -> Fixture {
        let demo = DemoDataSource()
        let list = try await demo.createList(name: "Einkauf", kind: .shopping)
        for name in ["a", "b", "c"] {
            _ = try await demo.addListItem(listId: list.id, draft: CustomListItemDraft(name: name, section: "Obst"))
        }
        let model = ListsViewModel(source: demo)
        await model.open(list)
        return Fixture(model: model, demo: demo, list: list)
    }

    func testTheNewOrderIsSavedAndComesBack() async throws {
        let fixture = try await listWithThree()
        let (model, demo, list) = (fixture.model, fixture.demo, fixture.list)
        await model.reorder(section: "Obst", from: IndexSet(integer: 0), to: 3)
        XCTAssertEqual(model.content.items.map(\.name), ["b", "c", "a"])
        let stored = try await demo.loadListItems(listId: list.id)
        XCTAssertEqual(stored.map(\.name), ["b", "c", "a"], "still so after loading again")
    }

    func testMovingToAnotherHeadingIsSaved() async throws {
        let fixture = try await listWithThree()
        let (model, demo, list) = (fixture.model, fixture.demo, fixture.list)
        await model.move(model.content.items[0], toSection: "Haushalt")
        let stored = try await demo.loadListItems(listId: list.id)
        XCTAssertEqual(stored.first { $0.name == "a" }?.section, "Haushalt")
        XCTAssertEqual(stored.map(\.name), ["b", "c", "a"])
    }

    func testMovingToTheHeadingItIsAlreadyUnderDoesNothing() async throws {
        let model = try await listWithThree().model
        var told = 0
        model.afterChange = { told += 1 }
        await model.move(model.content.items[0], toSection: "Obst")
        XCTAssertEqual(model.content.items.map(\.name), ["a", "b", "c"])
        XCTAssertEqual(told, 0)
    }

    func testAFailedSaveGivesTheOldOrderBack() async throws {
        let fixture = try await listWithThree()
        let (model, demo) = (fixture.model, fixture.demo)
        await demo.setReorderFails(true)
        await model.reorder(section: "Obst", from: IndexSet(integer: 0), to: 3)
        XCTAssertEqual(model.content.items.map(\.name), ["a", "b", "c"])
        XCTAssertNotNil(model.errorMessage)
    }

    func testReorderingTellsTheWatch() async throws {
        let model = try await listWithThree().model
        var told = 0
        model.afterChange = { told += 1 }
        await model.reorder(section: "Obst", from: IndexSet(integer: 0), to: 3)
        XCTAssertEqual(told, 1)
    }

    func testTheWatchGetsTheItemsInTheNewOrder() async throws {
        let fixture = try await listWithThree()
        let (model, demo) = (fixture.model, fixture.demo)
        await model.reorder(section: "Obst", from: IndexSet(integer: 0), to: 3)
        let lists = await WatchLists.load(from: demo)
        XCTAssertEqual(lists?.first?.lines.map(\.name), ["b", "c", "a"])
    }
}
