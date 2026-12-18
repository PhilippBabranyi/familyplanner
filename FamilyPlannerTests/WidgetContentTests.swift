import XCTest
@testable import FamilyPlanner

/// "The widget on the Home Screen shows what is still ahead today, and the right day even if I did not open the app."
final class WidgetContentTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()

    private func moment(_ day: String, _ hour: Int, _ minute: Int = 0) -> Date {
        let start = WeekBuilder.date(fromISO: day, calendar: calendar) ?? Date()
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: start) ?? start
    }

    private func entry(
        _ id: String, _ time: String?, task: Bool = false, done: Bool = false, cancelled: Bool? = nil
    ) -> TodaySnapshot.Entry {
        TodaySnapshot.Entry(
            id: id, time: time, title: "T-\(id)", who: nil, isTask: task, isDone: done, cancelled: cancelled
        )
    }

    private func day(_ title: String, madeAt: Date, entries: [TodaySnapshot.Entry], days: [TodaySnapshot]? = nil)
        -> TodaySnapshot {
        TodaySnapshot(
            dayTitle: title, madeAt: madeAt, holiday: nil, pickup: nil, entries: entries, cash: nil, days: days
        )
    }

    private func content(_ snapshot: TodaySnapshot?, at date: Date, limit: Int = 4) -> WidgetContent {
        WidgetContent.make(snapshot: snapshot, now: date, limit: limit, calendar: calendar)
    }

    func testWithoutASnapshotTheWidgetAsksToOpenTheApp() {
        XCTAssertEqual(content(nil, at: moment("2026-12-18", 9)).state, .noData)
    }

    func testAppointmentsThatAlreadyBeganAreNotShownAnymore() {
        let snapshot = day("Freitag", madeAt: moment("2026-12-18", 7), entries: [
            entry("a", "08:00"), entry("b", "10:30"), entry("c", "15:00")
        ])
        XCTAssertEqual(content(snapshot, at: moment("2026-12-18", 10, 30)).upcoming.map(\.id), ["b", "c"],
                       "an appointment that starts right now is still ahead")
        XCTAssertEqual(content(snapshot, at: moment("2026-12-18", 10, 31)).upcoming.map(\.id), ["c"])
    }

    func testTasksStayUntilTheyAreDoneAndDoneOrCancelledOnesNeverShow() {
        let snapshot = day("Freitag", madeAt: moment("2026-12-18", 7), entries: [
            entry("open", "08:00", task: true), entry("done", nil, task: true, done: true),
            entry("off", "20:00", cancelled: true), entry("plain", nil, task: true)
        ])
        XCTAssertEqual(content(snapshot, at: moment("2026-12-18", 12)).upcoming.map(\.id), ["open", "plain"])
    }

    func testOnlyTheLimitIsShownAndTheRestIsCounted() {
        let entries = (1...6).map { entry("e\($0)", "1\($0):00") }
        let result = content(day("Freitag", madeAt: moment("2026-12-18", 7), entries: entries),
                             at: moment("2026-12-18", 8), limit: 3)
        XCTAssertEqual(result.upcoming.count, 3)
        XCTAssertEqual(result.more, 3)
    }

    func testTheNextDayIsShownWhenTheAppWasNotOpenedSince() throws {
        let tomorrow = day("Samstag", madeAt: moment("2026-12-18", 7), entries: [entry("sat", "09:00")])
        let snapshot = day("Freitag", madeAt: moment("2026-12-18", 7), entries: [entry("fri", "09:00")],
                           days: [tomorrow])
        let result = content(snapshot, at: moment("2026-12-19", 8))
        XCTAssertEqual(result.upcoming.map(\.id), ["sat"])
        guard case let .day(shown) = result.state else { return XCTFail("expected a day") }
        XCTAssertEqual(shown.dayTitle, "Samstag")
    }

    func testAppointmentsOfTheDayFromTheWeekAreFilteredByTheClockToo() {
        let tomorrow = day(
            "Samstag", madeAt: moment("2026-12-18", 7), entries: [entry("early", "08:00"), entry("late", "17:00")]
        )
        let snapshot = day("Freitag", madeAt: moment("2026-12-18", 7), entries: [], days: [tomorrow])
        XCTAssertEqual(content(snapshot, at: moment("2026-12-19", 12)).upcoming.map(\.id), ["late"])
    }

    func testWhenTheWeekDoesNotReachAnymoreTheWidgetSaysOutdated() {
        let snapshot = day("Freitag", madeAt: moment("2026-12-18", 7), entries: [entry("fri", "09:00")],
                           days: [day("Samstag", madeAt: moment("2026-12-18", 7), entries: [])])
        XCTAssertEqual(content(snapshot, at: moment("2026-12-20", 8)).state, .outdated)
        XCTAssertEqual(content(snapshot, at: moment("2026-12-21", 8)).state, .outdated)
    }

    func testASnapshotFromTheFutureIsNotTrusted() {
        let snapshot = day("Freitag", madeAt: moment("2026-12-20", 7), entries: [entry("x", "09:00")])
        XCTAssertEqual(content(snapshot, at: moment("2026-12-18", 8)).state, .outdated)
    }

    func testTheWidgetLooksAgainWhenAnAppointmentHasPassedAndAtMidnight() {
        let snapshot = day("Freitag", madeAt: moment("2026-12-18", 7), entries: [
            entry("a", "08:00"), entry("b", "10:30"), entry("c", nil, task: true)
        ])
        let dates = WidgetContent.refreshDates(snapshot: snapshot, now: moment("2026-12-18", 9), calendar: calendar)
        XCTAssertEqual(dates, [moment("2026-12-18", 10, 31), moment("2026-12-19", 0)])
    }

    func testAnAppointmentLateInTheEveningDoesNotBreakTheRefreshDates() {
        let snapshot = day("Freitag", madeAt: moment("2026-12-18", 7), entries: [entry("late", "23:59")])
        let dates = WidgetContent.refreshDates(snapshot: snapshot, now: moment("2026-12-18", 22), calendar: calendar)
        XCTAssertEqual(dates, [moment("2026-12-19", 0)])
        XCTAssertEqual(WidgetContent.refreshDates(snapshot: nil, now: moment("2026-12-18", 22), calendar: calendar),
                       [moment("2026-12-19", 0)])
    }
}
