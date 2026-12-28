import XCTest
@testable import FamilyPlanner

/// "A deleted article comes back with Rückgängig, and nobody asks me before deleting one thing."
@MainActor
final class UndoEverywhereTests: XCTestCase {
    private func shopping(_ source: DemoDataSource) async throws -> (ListsViewModel, CustomList) {
        let model = ListsViewModel(source: source)
        let made = await model.create(name: "Einkauf", kind: .shopping)
        let list = try XCTUnwrap(made)
        await model.open(list)
        for name in ["Tomaten", "Gurke", "Salat"] { _ = await model.quickAdd(name, to: list) }
        return (model, list)
    }

    // MARK: Lists

    func testADeletedArticleComesBackToItsPlaceWithEverythingItHad() async throws {
        let source = DemoDataSource()
        let (model, list) = try await shopping(source)
        let cucumber = model.content.items[1]
        var draft = cucumber.draft
        draft.quantity = "2x"
        draft.note = "Bio"
        await model.update(cucumber, with: draft)
        await model.toggle(model.content.items[1])
        await model.remove(model.content.items[1])
        XCTAssertEqual(model.undoOffer, "Gurke")
        XCTAssertEqual(model.content.items.map(\.name), ["Tomaten", "Salat"])

        let restored = await model.undoDelete()
        XCTAssertTrue(restored)
        XCTAssertNil(model.undoOffer)
        XCTAssertEqual(model.content.items.map(\.name), ["Tomaten", "Gurke", "Salat"])
        await model.open(list)
        let back = try XCTUnwrap(model.content.items.first { $0.name == "Gurke" })
        XCTAssertEqual(back.quantity, "2x")
        XCTAssertEqual(back.note, "Bio")
        XCTAssertTrue(back.isDone)
        XCTAssertEqual(model.content.items.map(\.name), ["Tomaten", "Gurke", "Salat"], "the order is saved too")
    }

    func testTheArticleGoesBackToItsListEvenIfAnotherOneIsOpen() async throws {
        let source = DemoDataSource()
        let (model, list) = try await shopping(source)
        await model.remove(model.content.items[0])
        let made = await model.create(name: "Packliste", kind: .packing)
        await model.open(try XCTUnwrap(made))
        let restored = await model.undoDelete()
        XCTAssertTrue(restored)
        XCTAssertTrue(model.content.items.isEmpty, "the packing list stays empty")
        let stored = try await source.loadListItems(listId: list.id)
        XCTAssertTrue(stored.contains { $0.name == "Tomaten" })
    }

    func testIfItCannotBeSavedTheOfferStays() async throws {
        let source = DemoDataSource()
        let (model, _) = try await shopping(source)
        await model.remove(model.content.items[0])
        await source.setAddFails(true)
        let failed = await model.undoDelete()
        XCTAssertFalse(failed)
        XCTAssertEqual(model.undoOffer, "Tomaten")
        XCTAssertNotNil(model.errorMessage)
        await source.setAddFails(false)
        let restored = await model.undoDelete()
        XCTAssertTrue(restored)
        XCTAssertNil(model.errorMessage)
    }

    func testAnOfferThatWasDismissedIsGone() async throws {
        let (model, _) = try await shopping(DemoDataSource())
        await model.remove(model.content.items[0])
        model.dismissUndo()
        XCTAssertNil(model.undoOffer)
        let restored = await model.undoDelete()
        XCTAssertFalse(restored)
        XCTAssertEqual(model.content.items.count, 2)
    }

    // MARK: Occasions

    func testADeletedBirthdayComesBackWithEverythingItHad() async throws {
        let source = DemoDataSource()
        let model = OccasionsModel(source: source)
        await model.save(OccasionDraft(
            name: "Ben Test", kind: .birthday, month: 5, day: 3, year: 1980, remindDays: 14, giftTask: true
        ))
        let ben = try XCTUnwrap(model.occasions.first { $0.name == "Ben Test" })
        await model.delete(id: ben.id)
        XCTAssertEqual(model.undoOffer, "Ben Test")
        XCTAssertFalse(model.occasions.contains { $0.name == "Ben Test" })
        let restored = await model.undoDelete()
        XCTAssertTrue(restored)
        XCTAssertNil(model.undoOffer)
        let back = try XCTUnwrap(model.occasions.first { $0.name == "Ben Test" })
        XCTAssertEqual(back.month, 5)
        XCTAssertEqual(back.day, 3)
        XCTAssertEqual(back.year, 1980)
        XCTAssertEqual(back.remindDays, 14)
        XCTAssertTrue(back.giftTask)
    }

    // MARK: When there still is a question

    func testOnlyASeriesAndATimeAwayAreAskedFor() {
        func item(_ weekdays: Set<Weekday>) -> StoredCalendarItem {
            StoredCalendarItem(id: "i", title: "Turnen", startsOn: "2026-11-24", time: .at(9, 0), weekdays: weekdays)
        }
        XCTAssertFalse(WeekDeletion.appointment(item([])).needsQuestion)
        XCTAssertFalse(WeekDeletion.task(id: "t", title: "Kuchen").needsQuestion)
        XCTAssertTrue(WeekDeletion.appointment(item([.tuesday])).needsQuestion, "every week goes with it")
        let away = Absence(id: "a", label: "Urlaub", startsOn: "2026-12-20", endsOn: "2026-12-22", people: [])
        XCTAssertTrue(WeekDeletion.absence(away).needsQuestion, "it cannot be taken back")
    }

    // MARK: The other pages hear of it

    func testATaskFinishedOnItsPageIsFinishedInTheWeekToo() async {
        let model = TasksViewModel(source: DemoDataSource())
        await model.load()
        var changes = 0
        model.afterChange = { changes += 1 }
        await model.complete("gift")
        XCTAssertEqual(changes, 1)
        await model.complete("missing")
        XCTAssertEqual(changes, 1, "nothing happened, nothing to tell")
    }
}
