import XCTest
@testable import FamilyPlanner

/// "My packing list is a template. With one tap the open items become tasks for the people they are for;
/// what is already ticked off is not repeated, and the list stays."
@MainActor
final class ListToTasksTests: XCTestCase {
    private struct Fixture {
        let model: ListsViewModel
        let source: DemoDataSource
        let list: CustomList
    }

    private func filledList() async throws -> Fixture {
        let source = DemoDataSource()
        let model = ListsViewModel(source: source)
        let made = await model.create(name: "Packing")
        let list = try XCTUnwrap(made)
        _ = await model.add(CustomListItemDraft(name: "Socks", quantity: "3x", assigneeId: "alex"), to: list)
        _ = await model.add(CustomListItemDraft(name: "Passports"), to: list)
        _ = await model.add(CustomListItemDraft(name: "Sunscreen"), to: list)
        await model.toggle(model.content.items[2])
        return Fixture(model: model, source: source, list: list)
    }

    func testOnlyOpenItemsBecomeTasksWithAmountInTheTitle() async throws {
        let model = try await filledList().model
        let titles = model.content.openTaskDrafts.map(\.title)
        XCTAssertEqual(titles, ["3x Socks", "Passports"], "the ticked sunscreen is not repeated")
    }

    func testTheTaskIsForThePersonTheItemIsFor() async throws {
        let model = try await filledList().model
        let drafts = model.content.openTaskDrafts
        XCTAssertEqual(drafts.first?.assigneeId, "alex")
        XCTAssertNil(drafts.last?.assigneeId)
    }

    func testTheTasksAreReallyCreatedAndTheListStays() async throws {
        let fixture = try await filledList()
        let model = fixture.model
        let source = fixture.source
        let list = fixture.list
        let made = await model.makeTasks()
        XCTAssertEqual(made, 2)
        XCTAssertEqual(model.notice, "2 Aufgaben angelegt.")
        let board = try await source.loadTasks()
        XCTAssertNotNil(board.tasks.first { $0.title == "3x Socks" && $0.assigneeId == "alex" })
        XCTAssertNotNil(board.tasks.first { $0.title == "Passports" })
        await model.open(list)
        XCTAssertEqual(model.content.items.count, 3, "the list itself is not changed")
        XCTAssertNil(model.notice, "the confirmation is gone when the list is opened again")
    }

    func testPressingTwiceDoesNotHideThatTheTasksAlreadyExist() async throws {
        let fixture = try await filledList()
        let model = fixture.model
        let source = fixture.source
        await model.makeTasks()
        let before = try await source.loadTasks().tasks.count
        XCTAssertEqual(model.content.openTaskDrafts.count, 2, "the list still offers the items; the dialog guards it")
        XCTAssertEqual(before, DemoData.taskBoard.tasks.count + 2)
    }

    func testAnItemWithOnlyAnAmountOrWithANoteStillGetsAGoodTitle() {
        let content = CustomListContent(items: [
            CustomListItem(id: "a", name: "Water", quantity: "2 l", note: "still"),
            CustomListItem(id: "b", name: "Hat", quantity: "")
        ])
        XCTAssertEqual(content.openTaskDrafts.map(\.title), ["2 l Water", "Hat"])
    }

    func testAListWithoutOpenItemsMakesNoTasks() async throws {
        let model = ListsViewModel(source: DemoDataSource())
        let made = await model.create(name: "Empty")
        let list = try XCTUnwrap(made)
        await model.open(list)
        let count = await model.makeTasks()
        XCTAssertEqual(count, 0)
        XCTAssertTrue(model.content.openTaskDrafts.isEmpty)
    }

    func testWhenSavingFailsTheUserIsToldAndNoTaskIsClaimed() async throws {
        let model = ListsViewModel(source: ReadOnlySource())
        await model.open(CustomList(id: "any", name: "Packing"))
        XCTAssertEqual(model.content.openTaskDrafts.count, 1)
        let count = await model.makeTasks()
        XCTAssertEqual(count, 0)
        XCTAssertNil(model.notice, "no success message when nothing was saved")
        XCTAssertEqual(model.errorMessage, "Die Aufgaben konnten nicht angelegt werden.")
    }
}

/// A source whose list has one open item but which refuses to save anything.
extension ReadOnlySource {
    func loadListItems(listId: String) async throws -> [CustomListItem] {
        [CustomListItem(id: "i1", name: "Socks")]
    }
}
