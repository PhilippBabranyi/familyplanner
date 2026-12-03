import XCTest
@testable import FamilyPlanner

/// "On Sunday I want to see how much cash the coming week needs, and what for."
final class WeekCashTests: XCTestCase {
    private func item(_ id: String, _ hour: Int, cash: Int?) -> WeekItem {
        WeekItem(id: id, time: .at(hour, 0), title: id, tag: cash.map { .cash(cents: $0) })
    }

    private func plan(_ items: [Weekday: [WeekItem]]) -> WeekPlan {
        WeekPlan(pickup: DemoData.weekPlan.pickup, itemsByDay: items)
    }

    func testListsOnlyItemsThatNeedCashInDayAndTimeOrder() {
        let week = plan([
            .friday: [item("Trip", 9, cash: 1500)],
            .monday: [item("Late", 17, cash: 500), item("Early", 8, cash: 200), item("Free", 10, cash: nil)]
        ])
        XCTAssertEqual(week.cashEntries.map(\.title), ["Early", "Late", "Trip"])
        XCTAssertEqual(week.cashEntries.map(\.day), [.monday, .monday, .friday])
    }

    func testEntriesAddUpToTheWeeklySum() {
        let week = plan([.tuesday: [item("A", 8, cash: 1250)], .thursday: [item("B", 8, cash: 750)]])
        XCTAssertEqual(week.cashEntries.map(\.cents).reduce(0, +), 2000)
        XCTAssertEqual(week.cashNeededCents, 2000)
    }

    func testWeekWithoutCashHasNoEntries() {
        XCTAssertTrue(plan([.monday: [item("Free", 8, cash: nil)]]).cashEntries.isEmpty)
    }

    func testZeroAmountIsNotListed() {
        XCTAssertTrue(plan([.monday: [item("Zero", 8, cash: 0)]]).cashEntries.isEmpty)
    }

    func testDemoWeekListsSixtyEuros() {
        XCTAssertEqual(DemoData.weekPlan.cashEntries.map(\.cents).reduce(0, +), 6000)
    }

    // MARK: "besorgt" marks

    private let weekStart = WeekBuilder.date(fromISO: "2026-11-23", calendar: WeekBuilder.calendar()) ?? Date()

    private func built(ready: Set<String>) -> WeekPlan {
        let stored = StoredCalendarItem(
            id: "sitter", title: "Sitter", note: nil, startsOn: "2026-11-27", time: .at(19, 0), cashCents: 2000
        )
        let other = StoredCalendarItem(
            id: "swim", title: "Swim", note: nil, startsOn: "2026-11-24", time: .at(15, 0), cashCents: 1000
        )
        return WeekBuilder.plan(
            data: CalendarData(items: [stored, other], cashReady: ready),
            weekStart: weekStart, calendar: WeekBuilder.calendar()
        )
    }

    func testWithoutMarksEverythingIsStillToGet() {
        let week = built(ready: [])
        XCTAssertEqual(week.cashMissingCents, 3000)
        XCTAssertEqual(week.cashSummary, "Bargeld diese Woche: 30 € · noch 30 € zu besorgen")
    }

    func testAMarkedEntryIsNoLongerMissing() {
        let week = built(ready: ["sitter-2026-11-27"])
        XCTAssertEqual(week.cashMissingCents, 1000)
        XCTAssertEqual(week.cashEntries.first { $0.title == "Sitter" }?.isReady, true)
        XCTAssertEqual(week.cashEntries.first { $0.title == "Swim" }?.isReady, false)
        XCTAssertEqual(week.cashNeededCents, 3000, "the week's sum stays the same")
    }

    func testMarkIsPerDayNotForTheWholeSeries() {
        let weekly = StoredCalendarItem(
            id: "club", title: "Club", note: nil, startsOn: "2026-11-02", time: .at(16, 0),
            weekdays: [.monday, .wednesday], cashCents: 500
        )
        let week = WeekBuilder.plan(
            data: CalendarData(items: [weekly], cashReady: ["club-2026-11-23"]),
            weekStart: weekStart, calendar: WeekBuilder.calendar()
        )
        XCTAssertEqual(week.cashEntries.map(\.isReady), [true, false])
    }

    func testEverythingMarkedSaysSo() {
        let week = built(ready: ["sitter-2026-11-27", "swim-2026-11-24"])
        XCTAssertEqual(week.cashSummary, "Bargeld diese Woche: 30 € · alles besorgt")
    }

    func testNoCashMeansNoSummary() {
        XCTAssertNil(plan([.monday: [item("Free", 8, cash: nil)]]).cashSummary)
    }

    func testCashOfATaskCanBeMarkedToo() {
        let task = TaskItem(
            id: "T1", title: "Pay trip", dueOn: "2026-11-25", due: "bis 25.11.", status: .open, cashCents: 1500
        )
        let week = WeekBuilder.plan(
            data: CalendarData(datedTasks: [task], cashReady: ["T1-2026-11-25"]),
            weekStart: weekStart, calendar: WeekBuilder.calendar()
        )
        let entry = week.cashEntries.first
        XCTAssertEqual(entry?.sourceId, "T1")
        XCTAssertEqual(entry?.dayText, "2026-11-25")
        XCTAssertEqual(entry?.isReady, true)
    }
}

@MainActor
final class WeekCashViewModelTests: XCTestCase {
    private func loadedModel() async -> WeekViewModel {
        let today = WeekBuilder.date(fromISO: "2026-11-24", calendar: WeekBuilder.calendar()) ?? Date()
        let model = WeekViewModel(source: DemoDataSource(), now: today)
        await model.load()
        return model
    }

    func testMarkingCashAsAtHandIsKeptAndCanBeUndone() async throws {
        let model = await loadedModel()
        let entry = try XCTUnwrap(model.plan.cashEntries.first)
        XCTAssertFalse(entry.isReady)
        let before = model.plan.cashMissingCents

        let marked = await model.setCashReady(entry, ready: true)
        XCTAssertTrue(marked)
        XCTAssertEqual(model.plan.cashMissingCents, before - entry.cents)

        let unmarked = await model.setCashReady(entry, ready: false)
        XCTAssertTrue(unmarked)
        XCTAssertEqual(model.plan.cashMissingCents, before)
    }

    func testEntryWithoutSourceCannotBeMarked() async {
        let model = await loadedModel()
        let loose = CashEntry(id: "x", day: .monday, title: "Loose", cents: 100)
        let marked = await model.setCashReady(loose, ready: true)
        XCTAssertFalse(marked)
    }
}

/// "I only want to see the sum, and a small arrow on the right opens the single positions."
final class CashDisclosureTests: XCTestCase {
    private let entries = [
        CashEntry(id: "a", day: .monday, title: "Trip", cents: 500, sourceId: "s", dayText: "2026-11-23"),
        CashEntry(id: "b", day: .tuesday, title: "Cake", cents: 250, sourceId: "t", dayText: "2026-11-24"),
    ]

    func testAtFirstNoSinglePositionIsShown() {
        XCTAssertTrue(CashDisclosure().visible(entries).isEmpty)
    }

    func testTheArrowOpensAllPositionsAndClosesThemAgain() {
        var disclosure = CashDisclosure()
        disclosure.toggle()
        XCTAssertEqual(disclosure.visible(entries).map(\.id), ["a", "b"])
        disclosure.toggle()
        XCTAssertTrue(disclosure.visible(entries).isEmpty)
    }
}
