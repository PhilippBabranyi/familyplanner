import XCTest
@testable import FamilyPlanner

/// "A finished list, like the Christmas shopping list, goes into the archive instead of being deleted."
@MainActor
final class ListArchiveTests: XCTestCase {
    private struct Fixture {
        let model: ListsViewModel
        let demo: DemoDataSource
        let christmas: CustomList
        let weekly: CustomList
    }

    private func fixture() async throws -> Fixture {
        let demo = DemoDataSource()
        let christmas = try await demo.createList(name: "Weihnachten", kind: .shopping)
        let weekly = try await demo.createList(name: "Wocheneinkauf", kind: .shopping)
        _ = try await demo.addListItem(listId: christmas.id, draft: CustomListItemDraft(name: "Gans"))
        let model = ListsViewModel(source: demo)
        await model.load()
        return Fixture(model: model, demo: demo, christmas: christmas, weekly: weekly)
    }

    func testANewListIsNotArchived() async throws {
        let model = try await fixture().model
        XCTAssertEqual(model.openLists.map(\.name), ["Weihnachten", "Wocheneinkauf"])
        XCTAssertTrue(model.archivedLists.isEmpty)
    }

    func testAnArchivedListMovesToTheArchiveAndKeepsItsItems() async throws {
        let fixture = try await fixture()
        let model = fixture.model
        let archived = await model.setArchived(fixture.christmas, true)
        XCTAssertTrue(archived)
        XCTAssertEqual(model.openLists.map(\.name), ["Wocheneinkauf"])
        XCTAssertEqual(model.archivedLists.map(\.name), ["Weihnachten"])
        let items = try await fixture.demo.loadListItems(listId: fixture.christmas.id)
        XCTAssertEqual(items.map(\.name), ["Gans"], "nothing is deleted")
    }

    func testArchivingIsReallySavedNotOnlyShown() async throws {
        let fixture = try await fixture()
        await fixture.model.setArchived(fixture.christmas, true)
        let reloaded = ListsViewModel(source: fixture.demo)
        await reloaded.load()
        XCTAssertEqual(reloaded.archivedLists.map(\.name), ["Weihnachten"])
    }

    func testAnArchivedListCanBeOpenedAgain() async throws {
        let fixture = try await fixture()
        let model = fixture.model
        await model.setArchived(fixture.christmas, true)
        await model.setArchived(fixture.christmas, false)
        XCTAssertEqual(model.openLists.map(\.name), ["Weihnachten", "Wocheneinkauf"])
        XCTAssertTrue(model.archivedLists.isEmpty)
    }

    func testAFailedSaveBringsTheListBack() async throws {
        let fixture = try await fixture()
        let model = fixture.model
        await fixture.demo.setArchiveFails(true)
        let archived = await model.setArchived(fixture.christmas, true)
        XCTAssertFalse(archived)
        XCTAssertEqual(model.openLists.map(\.name), ["Weihnachten", "Wocheneinkauf"])
        XCTAssertEqual(model.errorMessage, "Die Liste konnte nicht archiviert werden.")
    }

    func testArchivingTellsTheWatch() async throws {
        let fixture = try await fixture()
        var told = 0
        fixture.model.afterChange = { told += 1 }
        await fixture.model.setArchived(fixture.christmas, true)
        XCTAssertEqual(told, 1)
    }

    func testAnArchivedListIsNotOnTheWatch() async throws {
        let fixture = try await fixture()
        await fixture.model.setArchived(fixture.christmas, true)
        let lists = await WatchLists.load(from: fixture.demo)
        XCTAssertEqual(lists?.map(\.name), ["Wocheneinkauf"])
    }

    func testARecipeIsNotOfferedToAnArchivedList() async throws {
        let fixture = try await fixture()
        await fixture.model.setArchived(fixture.christmas, true)
        let recipe = RecipeViewModel(source: fixture.demo)
        await recipe.loadTargets()
        XCTAssertEqual(recipe.shoppingLists.map(\.name), ["Wocheneinkauf"])
    }

    func testRenamingAListKeepsItInTheArchive() async throws {
        let fixture = try await fixture()
        await fixture.model.setArchived(fixture.christmas, true)
        let archived = try XCTUnwrap(fixture.model.archivedLists.first)
        await fixture.model.rename(archived, to: "Weihnachten 2026")
        XCTAssertEqual(fixture.model.archivedLists.map(\.name), ["Weihnachten 2026"])
    }
}
