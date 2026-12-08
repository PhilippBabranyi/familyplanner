import XCTest
@testable import FamilyPlanner

/// "If the piano lesson is cancelled, I long-press it and mark it as cancelled. It stays in the list, so that
/// nobody wonders, but it is clearly crossed out and nothing rings or is counted for it."
final class CancelledEventTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()
    private var weekStart: Date { WeekBuilder.weekStart(
        containing: WeekBuilder.date(fromISO: "2026-11-24", calendar: calendar) ?? Date(), calendar: calendar
    ) }

    private func piano(cashCents: Int? = nil, weekdays: Set<Weekday> = []) -> StoredCalendarItem {
        StoredCalendarItem(
            id: "piano", title: "Klavier", startsOn: "2026-11-24", time: .at(15, 0), weekdays: weekdays,
            assigneeId: "alex", assignee: "alex", cashCents: cashCents, alarmMinutes: 60
        )
    }

    private func plan(_ data: CalendarData) -> WeekPlan {
        WeekBuilder.plan(data: data, weekStart: weekStart, calendar: calendar)
    }

    func testACancelledEventStaysInTheWeekAndIsMarked() {
        let data = CalendarData(items: [piano()], cancelled: ["piano-2026-11-24"])
        let items = plan(data).items(on: .tuesday)
        XCTAssertEqual(items.map(\.title), ["Klavier"])
        XCTAssertTrue(items[0].cancelled)
    }

    func testAnEventNobodyCancelledIsNotMarked() {
        XCTAssertFalse(plan(CalendarData(items: [piano()])).items(on: .tuesday)[0].cancelled)
    }

    func testOnlyTheCancelledDayOfASeriesIsCancelled() {
        let series = piano(weekdays: [.tuesday, .thursday])
        let data = CalendarData(items: [series], cancelled: ["piano-2026-11-24"])
        let week = plan(data)
        XCTAssertTrue(week.items(on: .tuesday)[0].cancelled)
        XCTAssertFalse(week.items(on: .thursday)[0].cancelled)
    }

    func testNoAlarmRingsForACancelledEvent() {
        let now = WeekBuilder.date(fromISO: "2026-11-24", calendar: calendar)?.addingTimeInterval(7 * 3600) ?? Date()
        let open = AlarmPlanner.alarms(
            for: "alex", calendars: [CalendarData(items: [piano()])], now: now, calendar: calendar
        )
        let cancelled = AlarmPlanner.alarms(
            for: "alex", calendars: [CalendarData(items: [piano()], cancelled: ["piano-2026-11-24"])],
            now: now, calendar: calendar
        )
        XCTAssertEqual(open.count, 1, "without the mark the alarm is there")
        XCTAssertTrue(cancelled.isEmpty)
    }

    func testCashForACancelledEventIsNotNeeded() {
        let data = CalendarData(items: [piano(cashCents: 4000)], cancelled: ["piano-2026-11-24"])
        XCTAssertEqual(plan(data).cashNeededCents, 0)
        XCTAssertEqual(plan(CalendarData(items: [piano(cashCents: 4000)])).cashNeededCents, 4000)
    }

    func testTheWatchGetsTheMarkToo() {
        let now = WeekBuilder.date(fromISO: "2026-11-24", calendar: calendar)?.addingTimeInterval(8 * 3600) ?? Date()
        let data = CalendarData(items: [piano()], cancelled: ["piano-2026-11-24"])
        let snapshot = TodaySnapshot.make(calendars: [data], members: [], now: now, calendar: calendar)
        XCTAssertEqual(snapshot.entries.map(\.cancelled), [true])
    }

    @MainActor
    func testMarkingAndUnmarkingThroughTheModel() async throws {
        let now = WeekBuilder.date(fromISO: "2026-11-25", calendar: calendar) ?? Date()
        let model = WeekViewModel(source: DemoDataSource(), now: now)
        await model.load()
        let library = try XCTUnwrap(model.plan.items(on: .wednesday).first { $0.sourceId == "wed-library" })
        XCTAssertFalse(library.cancelled)
        let marked = await model.setCancelled(library, cancelled: true)
        XCTAssertTrue(marked)
        let after = try XCTUnwrap(model.plan.items(on: .wednesday).first { $0.sourceId == "wed-library" })
        XCTAssertTrue(after.cancelled)
        _ = await model.setCancelled(after, cancelled: false)
        let back = try XCTUnwrap(model.plan.items(on: .wednesday).first { $0.sourceId == "wed-library" })
        XCTAssertFalse(back.cancelled)
    }
}
