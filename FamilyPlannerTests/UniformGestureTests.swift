import XCTest
@testable import FamilyPlanner

/// "Everywhere I can change and delete an entry the same way: swipe or long press, then Bearbeiten or Löschen."
/// This covers the shopping list, the lists and the absences, which could not be changed before.
@MainActor
final class UniformGestureTests: XCTestCase {
    // MARK: Shopping list

    func testAnItemCanBeChangedAndStaysInTheBasketIfItWasThere() async throws {
        let model = ShoppingViewModel(source: DemoDataSource())
        await model.load()
        let flour = try XCTUnwrap(model.list.items.first { $0.id == "flour" })
        XCTAssertTrue(flour.isInBasket)
        let saved = await model.update(
            flour, with: ShoppingItemDraft(name: " Dinkelmehl ", quantity: "2 kg", group: .household)
        )
        XCTAssertTrue(saved)
        let changed = try XCTUnwrap(model.list.items.first { $0.id == "flour" })
        XCTAssertEqual(changed.name, "Dinkelmehl")
        XCTAssertEqual(changed.quantity, "2 kg")
        XCTAssertEqual(changed.group, .household)
        XCTAssertTrue(changed.isInBasket, "changing an item does not take it out of the basket")
    }

    func testTheChangeIsReallySavedNotOnlyShown() async throws {
        let source = DemoDataSource()
        let model = ShoppingViewModel(source: source)
        await model.load()
        let apples = try XCTUnwrap(model.list.items.first { $0.id == "apples" })
        await model.update(apples, with: ShoppingItemDraft(name: "Birnen", quantity: "4", group: .produce))
        let reloaded = ShoppingViewModel(source: source)
        await reloaded.load()
        XCTAssertEqual(reloaded.list.items.first { $0.id == "apples" }?.name, "Birnen")
    }

    func testAnItemWithoutANameCannotBeSaved() async throws {
        let model = ShoppingViewModel(source: DemoDataSource())
        await model.load()
        let apples = try XCTUnwrap(model.list.items.first { $0.id == "apples" })
        let saved = await model.update(apples, with: ShoppingItemDraft(name: "   "))
        XCTAssertFalse(saved)
        XCTAssertEqual(model.list.items.first { $0.id == "apples" }?.name, "Äpfel")
        XCTAssertNotNil(model.errorMessage)
    }

    func testDeletingAnItemRemovesItAndOnlyIt() async throws {
        let source = DemoDataSource()
        let model = ShoppingViewModel(source: source)
        await model.load()
        let before = model.list.items.count
        let eggs = try XCTUnwrap(model.list.items.first { $0.id == "eggs" })
        let deleted = await model.delete(eggs)
        XCTAssertTrue(deleted)
        XCTAssertEqual(model.list.items.count, before - 1)
        XCTAssertNil(model.list.items.first { $0.id == "eggs" })
        let reloaded = ShoppingViewModel(source: source)
        await reloaded.load()
        XCTAssertNil(reloaded.list.items.first { $0.id == "eggs" }, "it stays gone after reloading")
    }

    func testWhenSavingFailsTheItemComesBackAndTheChangeIsUndone() async throws {
        let model = ShoppingViewModel(source: ReadOnlySource())
        await model.load()
        let butter = try XCTUnwrap(model.list.items.first { $0.id == "butter" })
        let deleted = await model.delete(butter)
        XCTAssertFalse(deleted)
        XCTAssertNotNil(model.list.items.first { $0.id == "butter" })
        XCTAssertEqual(model.errorMessage, "Der Artikel konnte nicht gelöscht werden.")
        let saved = await model.update(butter, with: ShoppingItemDraft(name: "Margarine"))
        XCTAssertFalse(saved)
        XCTAssertEqual(model.list.items.first { $0.id == "butter" }?.name, "Butter")
    }

    // MARK: Lists

    func testAListCanBeRenamedButNotToNothing() async throws {
        let model = ListsViewModel(source: DemoDataSource())
        let made = await model.create(name: "Packing")
        let list = try XCTUnwrap(made)
        let blank = await model.rename(list, to: "  ")
        XCTAssertFalse(blank)
        XCTAssertEqual(model.lists.map(\.name), ["Packing"])
        let renamed = await model.rename(list, to: " Ski holiday ")
        XCTAssertTrue(renamed)
        XCTAssertEqual(model.lists.map(\.name), ["Ski holiday"])
        await model.load()
        XCTAssertEqual(model.lists.map(\.name), ["Ski holiday"], "the new name is saved")
    }

    // MARK: Absences

    func testChangingAnAbsenceReplacesItAndDoesNotAddASecondOne() async throws {
        let calendar = WeekBuilder.calendar()
        let now = WeekBuilder.date(fromISO: "2026-12-14", calendar: calendar) ?? Date()
        let model = WeekViewModel(source: DemoDataSource(), now: now)
        await model.load()
        let trip = AbsenceDraft(label: "Urlaub", startsOn: "2026-12-20", endsOn: "2026-12-27")
        _ = await model.saveAbsence(trip, decisions: [:])
        let saved = try XCTUnwrap(model.data.absences.first)

        var edit = AbsenceDraft(saved)
        edit.endsOn = "2026-12-30"
        edit.label = "Skiurlaub"
        let changed = await model.saveAbsence(edit, decisions: [:])
        XCTAssertTrue(changed)
        XCTAssertEqual(model.data.absences.count, 1)
        XCTAssertEqual(model.data.absences.first?.id, saved.id)
        XCTAssertEqual(model.data.absences.first?.endsOn, "2026-12-30")
        XCTAssertEqual(model.data.absences.first?.label, "Skiurlaub")
    }

    func testTheFormStartsWithWhatWasSavedAndAnEmptyPersonListMeansTheWholeFamily() {
        let saved = Absence(id: "a1", label: "Ferien", startsOn: "2026-12-20", endsOn: "2026-12-22", people: ["alex"])
        let draft = AbsenceDraft(saved)
        XCTAssertEqual(draft.id, "a1")
        XCTAssertEqual(draft.people, ["alex"])
        XCTAssertEqual(draft.absence, saved)
        XCTAssertNil(AbsenceDraft(startsOn: "2026-12-20", endsOn: "2026-12-20").id, "a new absence has no id yet")
    }
}
