import XCTest
@testable import FamilyPlanner

/// "If I delete an entry by mistake, I can take it back right away."
@MainActor
final class UndoDeleteTests: XCTestCase {
    private func weekModel() async -> WeekViewModel {
        let model = WeekViewModel(source: DemoDataSource())
        await model.load()
        return model
    }

    func testAfterDeletingAnEntryTheUndoOfferNamesIt() async {
        let model = await weekModel()
        _ = await model.deleteItem(id: "tue-dentist")
        XCTAssertEqual(model.undoOffer, "Zahnarzt anrufen")
        XCTAssertNil(model.storedItem(id: "tue-dentist"))
    }

    func testUndoBringsTheEntryBackWithAllItsDetails() async {
        let model = await weekModel()
        let before = model.storedItem(id: "tue-helper")
        _ = await model.deleteItem(id: "tue-helper")
        let restored = await model.undoDelete()
        XCTAssertTrue(restored)
        let back = model.data.items.first { $0.title == "Haushaltshilfe kommt" }
        XCTAssertEqual(back?.startsOn, before?.startsOn)
        XCTAssertEqual(back?.time, before?.time)
        XCTAssertEqual(back?.cashCents, 4000)
        XCTAssertEqual(back?.assigneeId, before?.assigneeId)
        XCTAssertNil(model.undoOffer)
    }

    func testUndoBringsBackASeriesAsOneSeries() async {
        let source = DemoDataSource()
        let model = WeekViewModel(source: source)
        await model.load()
        let series = CalendarItemDraft(
            id: nil, title: "Schwimmkurs", note: "", startsOn: "2026-11-23", time: .at(16, 0),
            weekdays: [.monday, .wednesday], repeatUntil: "2026-12-23", skipHolidays: true,
            assigneeId: nil, cashCents: nil, alarmMinutes: 30, source: nil
        )
        _ = await model.save(series)
        let id = model.data.items.first { $0.title == "Schwimmkurs" }?.id ?? ""
        _ = await model.deleteItem(id: id)
        _ = await model.undoDelete()
        let back = model.data.items.filter { $0.title == "Schwimmkurs" }
        XCTAssertEqual(back.count, 1)
        XCTAssertEqual(back.first?.weekdays, [.monday, .wednesday])
        XCTAssertEqual(back.first?.repeatUntil, "2026-12-23")
        XCTAssertEqual(back.first?.skipHolidays, true)
        XCTAssertEqual(back.first?.alarmMinutes, 30)
    }

    func testWithoutADeletionThereIsNothingToUndo() async {
        let model = await weekModel()
        let restored = await model.undoDelete()
        XCTAssertFalse(restored)
        XCTAssertNil(model.undoOffer)
    }

    func testDismissingTheOfferTakesItAwayForGood() async {
        let model = await weekModel()
        _ = await model.deleteItem(id: "tue-dentist")
        model.dismissUndo()
        XCTAssertNil(model.undoOffer)
        let restored = await model.undoDelete()
        XCTAssertFalse(restored)
        XCTAssertNil(model.storedItem(id: "tue-dentist"))
    }

    func testDeletingATaskCanBeTakenBackToo() async {
        let model = TasksViewModel(source: DemoDataSource())
        await model.load()
        _ = await model.delete(id: "gift")
        XCTAssertEqual(model.undoOffer, "Geschenk für Oma besorgen")
        XCTAssertNil(model.board.tasks.first { $0.id == "gift" })
        let restored = await model.undoDelete()
        XCTAssertTrue(restored)
        let back = model.board.tasks.first { $0.title == "Geschenk für Oma besorgen" }
        XCTAssertEqual(back?.status, .open)
        XCTAssertNil(model.undoOffer)
    }

    func testAFailedDeletionOffersNoUndo() async {
        let model = TasksViewModel(source: DemoDataSource())
        await model.load()
        _ = await model.delete(id: "does-not-exist")
        XCTAssertNil(model.undoOffer)
    }
}
