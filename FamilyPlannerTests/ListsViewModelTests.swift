import XCTest
@testable import FamilyPlanner

@MainActor
final class ListsViewModelTests: XCTestCase {
    private func model() -> ListsViewModel { ListsViewModel(source: DemoDataSource()) }

    func testANewListAppearsAndABlankNameIsRefused() async throws {
        let model = model()
        let none = await model.create(name: "   ")
        XCTAssertNil(none)
        let list = await model.create(name: " Beach holiday ")
        XCTAssertEqual(list?.name, "Beach holiday")
        XCTAssertEqual(model.lists.map(\.name), ["Beach holiday"])
    }

    func testAnItemCanBeAddedTickedAndTheTickSurvivesReloading() async throws {
        let model = model()
        let made = await model.create(name: "Packing")
        let list = try XCTUnwrap(made)
        let added = await model.add(
            CustomListItemDraft(name: "Sunscreen", quantity: "2", section: "Pharmacy"), to: list
        )
        XCTAssertTrue(added)
        await model.toggle(model.content.items[0])
        XCTAssertEqual(model.content.progressText, "1 von 1 erledigt")
        await model.open(list)
        XCTAssertTrue(model.content.items[0].isDone, "the tick was saved, not only shown")
        XCTAssertEqual(model.content.items[0].section, "Pharmacy")
    }

    func testAnItemWithoutNameIsNotAdded() async throws {
        let model = model()
        let made = await model.create(name: "Packing")
        let list = try XCTUnwrap(made)
        let added = await model.add(CustomListItemDraft(name: "  "), to: list)
        XCTAssertFalse(added)
        XCTAssertTrue(model.content.items.isEmpty)
    }

    func testACopyHasTheSameItemsButNothingTickedAndTheOriginalStaysUntouched() async throws {
        let model = model()
        let made = await model.create(name: "Summer 2026")
        let list = try XCTUnwrap(made)
        await model.add(CustomListItemDraft(name: "Passport", section: "Documents"), to: list)
        await model.toggle(model.content.items[0])
        let duplicated = await model.duplicate(list, as: "Summer 2027")
        let copy = try XCTUnwrap(duplicated)
        await model.open(copy)
        XCTAssertEqual(model.content.items.map(\.name), ["Passport"])
        XCTAssertEqual(model.content.items[0].section, "Documents")
        XCTAssertFalse(model.content.items[0].isDone)
        await model.open(list)
        XCTAssertTrue(model.content.items[0].isDone, "the old list keeps its ticks")
    }

    /// "When I come back to the list it jumps to the top": it was emptied before every reload.
    func testComingBackToTheOpenListKeepsItsEntriesWhileTheyAreLoadedAgain() async throws {
        let model = model()
        let made = await model.create(name: "Packing")
        let list = try XCTUnwrap(made)
        await model.open(list)
        await model.add(CustomListItemDraft(name: "Sunscreen"), to: list)
        model.startShowing(list)
        XCTAssertEqual(model.content.items.map(\.name), ["Sunscreen"])
    }

    func testAnotherListNeverShowsTheEntriesOfTheLastOne() async throws {
        let model = model()
        let made = await model.create(name: "Packing")
        let list = try XCTUnwrap(made)
        let madeToo = await model.create(name: "Party")
        let other = try XCTUnwrap(madeToo)
        await model.open(list)
        await model.add(CustomListItemDraft(name: "Sunscreen"), to: list)
        model.startShowing(other)
        XCTAssertTrue(model.content.items.isEmpty)
    }

    func testDeletingAListRemovesItFromTheOverview() async throws {
        let model = model()
        let made = await model.create(name: "Party")
        let list = try XCTUnwrap(made)
        let deleted = await model.delete(list)
        XCTAssertTrue(deleted)
        XCTAssertTrue(model.lists.isEmpty)
        await model.load()
        XCTAssertTrue(model.lists.isEmpty)
    }

    func testDeletingAnItemRemovesIt() async throws {
        let model = model()
        let made = await model.create(name: "Party")
        let list = try XCTUnwrap(made)
        await model.add(CustomListItemDraft(name: "Balloons"), to: list)
        await model.remove(model.content.items[0])
        await model.open(list)
        XCTAssertTrue(model.content.items.isEmpty)
    }

    func testAnItemCanBeChangedLaterAndKeepsItsTick() async throws {
        let model = model()
        let made = await model.create(name: "Packing")
        let list = try XCTUnwrap(made)
        await model.add(CustomListItemDraft(name: "Shirt", quantity: "2"), to: list)
        await model.toggle(model.content.items[0])
        let changed = await model.update(
            model.content.items[0],
            with: CustomListItemDraft(name: " T-shirt ", quantity: "5", note: "thin", section: "Clothes")
        )
        XCTAssertTrue(changed)
        await model.open(list)
        let item = model.content.items[0]
        XCTAssertEqual([item.name, item.quantity, item.note, item.section], ["T-shirt", "5", "thin", "Clothes"])
        XCTAssertTrue(item.isDone, "changing an item does not untick it")
    }

    func testAnItemCannotBeChangedToAnEmptyName() async throws {
        let model = model()
        let made = await model.create(name: "Packing")
        let list = try XCTUnwrap(made)
        await model.add(CustomListItemDraft(name: "Shirt"), to: list)
        let changed = await model.update(model.content.items[0], with: CustomListItemDraft(name: "  "))
        XCTAssertFalse(changed)
        await model.open(list)
        XCTAssertEqual(model.content.items[0].name, "Shirt")
    }
}
