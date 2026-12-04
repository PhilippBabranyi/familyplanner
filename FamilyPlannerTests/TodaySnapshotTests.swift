import XCTest
@testable import FamilyPlanner

/// "On the watch I see what is on today: pickup with who picks up, my appointments and tasks in time order."
final class TodaySnapshotTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()
    // Thursday, 3 December 2026, 08:00.
    private var now: Date {
        WeekBuilder.date(fromISO: "2026-12-03", calendar: calendar)?.addingTimeInterval(8 * 3600) ?? Date()
    }
    private let members = [Member(id: "m-alex", name: "Alex"), Member(id: "m-sam", name: "Sam")]

    private func item(
        _ id: String,
        _ title: String,
        _ start: String,
        on day: String = "2026-12-03"
    ) -> StoredCalendarItem {
        StoredCalendarItem(id: id, title: title, startsOn: day, time: TimeOfDay(databaseValue: start) ?? .at(0, 0))
    }

    private func make(_ data: CalendarData) -> TodaySnapshot {
        TodaySnapshot.make(calendars: [data], members: members, now: now)
    }

    func testTodaysAppointmentsAreListedEarliestFirst() {
        var data = CalendarData()
        data.items = [item("b", "Zahnarzt", "16:30"), item("a", "Schwimmen", "09:00")]
        XCTAssertEqual(make(data).entries.map(\.title), ["Schwimmen", "Zahnarzt"])
        XCTAssertEqual(make(data).entries.first?.time, "09:00")
    }

    func testAppointmentsOfOtherDaysAreLeftOut() {
        var data = CalendarData()
        data.items = [item("a", "Gestern", "09:00", on: "2026-12-02"), item("b", "Heute", "10:00")]
        XCTAssertEqual(make(data).entries.map(\.title), ["Heute"])
    }

    func testPickupWithNobodyEnteredSaysSo() {
        var data = CalendarData()
        data.pickups = [.thursday: .at(15, 20)]
        data.child = PickupChild(id: "c1", name: "Kim")
        XCTAssertEqual(make(data).pickup, "Pickup Kim 15:20 · noch niemand eingetragen")
    }

    func testPickupNamesThePersonWhoPicksUp() {
        var data = CalendarData()
        data.pickups = [.thursday: .at(15, 20)]
        data.child = PickupChild(id: "c1", name: "Kim")
        data.pickupDrivers = ["2026-12-03": "m-sam"]
        XCTAssertEqual(make(data).pickup, "Pickup Kim 15:20 · Sam")
    }

    func testChangedPickupTimeOfTodayWins() {
        var data = CalendarData()
        data.pickups = [.thursday: .at(15, 20)]
        data.pickupOverrides = ["2026-12-03": .time(.at(13, 0))]
        XCTAssertTrue(make(data).pickup?.contains("13:00") == true)
    }

    func testHolidayShowsItsNameAndHasNoPickup() {
        var data = CalendarData()
        data.pickups = [.thursday: .at(15, 20)]
        data.holidays = [Holiday(id: "h", name: "Herbstferien", startsOn: "2026-12-01", endsOn: "2026-12-05")]
        let snapshot = make(data)
        XCTAssertEqual(snapshot.holiday, "Herbstferien")
        XCTAssertNil(snapshot.pickup)
    }

    func testNothingTodayGivesAnEmptyButValidSnapshot() {
        let snapshot = make(CalendarData())
        XCTAssertTrue(snapshot.entries.isEmpty)
        XCTAssertNil(snapshot.pickup)
        XCTAssertNil(snapshot.cash)
        XCTAssertEqual(snapshot.dayTitle, "Donnerstag, 3. Dezember")
    }

    func testTheSnapshotSurvivesTheTripToTheWatch() throws {
        var data = CalendarData()
        data.items = [item("a", "Schwimmen", "09:00")]
        let snapshot = make(data)
        let bytes = try JSONEncoder().encode(snapshot)
        XCTAssertEqual(try JSONDecoder().decode(TodaySnapshot.self, from: bytes), snapshot)
    }

    func testTasksWithoutATimeComeAfterTheTimedEntries() {
        var data = CalendarData()
        data.items = [item("a", "Schwimmen", "09:00")]
        data.datedTasks = [TaskItem(
            id: "t1", title: "Brotdose", assignee: nil, assigneeId: nil, dueOn: "2026-12-03", dueTime: nil,
            due: "heute", status: .open, cashCents: nil, source: nil, seriesId: nil, alarmMinutes: nil, doneAt: nil
        )]
        let entries = make(data).entries
        XCTAssertEqual(entries.map(\.title), ["Schwimmen", "Brotdose"])
        XCTAssertNil(entries.last?.time)
        XCTAssertEqual(entries.last?.isTask, true)
    }

    func testCashNeededTodayIsMentioned() {
        var data = CalendarData()
        var cash = item("a", "Ausflug", "09:00")
        cash.cashCents = 500
        data.items = [cash]
        XCTAssertEqual(make(data).cash, "Bargeld heute: 5 €")
    }
}
