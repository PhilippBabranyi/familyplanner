import XCTest
@testable import FamilyPlanner

/// "I deleted an entry and it comes back when the list is loaded again; pulling down once makes it vanish."
/// A load that was asked for before the deletion must never bring the entry back.
@MainActor
final class StaleReloadTests: XCTestCase {
    func testAnArticleDeletedWhileTheListIsLoadingDoesNotComeBack() async throws {
        let source = DemoDataSource(readDelay: .milliseconds(300))
        let model = ShoppingViewModel(source: source)
        await model.load()
        let eggs = try XCTUnwrap(model.list.items.first { $0.id == "eggs" })

        let slowLoad = Task { await model.load() }
        try await Task.sleep(for: .milliseconds(80))
        let deleted = await model.delete(eggs)
        await slowLoad.value

        XCTAssertTrue(deleted)
        XCTAssertNil(model.list.items.first { $0.id == "eggs" }, "the late answer still contained it")
    }

    func testAnArticleWhoseDeletionFailedIsShownAgainAfterLoading() async throws {
        let model = ShoppingViewModel(source: ReadOnlySource())
        await model.load()
        let milk = try XCTUnwrap(model.list.items.first)
        let deleted = await model.delete(milk)
        XCTAssertFalse(deleted)
        await model.load()
        XCTAssertNotNil(model.list.items.first { $0.id == milk.id }, "a failed delete must not hide the article")
    }

    func testAListEntryDeletedWhileTheListIsLoadingDoesNotComeBack() async throws {
        let source = DemoDataSource(readDelay: .milliseconds(300))
        let list = try await source.createList(name: "Packliste")
        _ = try await source.addListItem(listId: list.id, draft: CustomListItemDraft(name: "Mütze"))
        _ = try await source.addListItem(listId: list.id, draft: CustomListItemDraft(name: "Schal"))
        let model = ListsViewModel(source: source)
        await model.open(list)
        let hat = try XCTUnwrap(model.content.items.first { $0.name == "Mütze" })

        let slowLoad = Task { await model.open(list) }
        try await Task.sleep(for: .milliseconds(80))
        await model.remove(hat)
        await slowLoad.value

        XCTAssertEqual(model.content.items.map(\.name), ["Schal"], "the late answer brought the entry back")
    }

    func testAListEntryStaysGoneAfterReopeningTheList() async throws {
        let source = DemoDataSource()
        let list = try await source.createList(name: "Packliste")
        _ = try await source.addListItem(listId: list.id, draft: CustomListItemDraft(name: "Mütze"))
        let model = ListsViewModel(source: source)
        await model.open(list)
        await model.remove(try XCTUnwrap(model.content.items.first))
        await model.open(list)
        XCTAssertTrue(model.content.items.isEmpty)
        let fresh = ListsViewModel(source: source)
        await fresh.open(list)
        XCTAssertTrue(fresh.content.items.isEmpty, "it is really deleted, not only hidden")
    }
}
