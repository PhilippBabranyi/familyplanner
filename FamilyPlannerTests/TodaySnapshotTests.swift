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
        XCTAssertEqual(make(data).pickup, "Abholung Kim 15:20 · noch niemand eingetragen")
    }

    func testPickupNamesThePersonWhoPicksUp() {
        var data = CalendarData()
        data.pickups = [.thursday: .at(15, 20)]
        data.child = PickupChild(id: "c1", name: "Kim")
        data.pickupDrivers = ["2026-12-03": "m-sam"]
        XCTAssertEqual(make(data).pickup, "Abholung Kim 15:20 · Sam")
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

/// "On the watch I see who is away today."
final class TodaySnapshotAwayTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()
    private var now: Date {
        WeekBuilder.date(fromISO: "2026-12-03", calendar: calendar)?.addingTimeInterval(8 * 3600) ?? Date()
    }
    private let members = [Member(id: "m-alex", name: "Alex"), Member(id: "m-sam", name: "Sam")]

    private func make(_ absences: [Absence], at date: Date? = nil) -> TodaySnapshot {
        var data = CalendarData()
        data.absences = absences
        return TodaySnapshot.make(calendars: [data], members: members, now: date ?? now)
    }

    private func trip(_ first: String, _ last: String, people: Set<String>, label: String = "Skiurlaub") -> Absence {
        Absence(id: "a1", label: label, startsOn: first, endsOn: last, people: people)
    }

    func testNobodyAwayLeavesTheLineOut() {
        XCTAssertNil(make([]).away)
    }

    func testNamedPeopleAreListedWithTheTrip() {
        let snapshot = make([trip("2026-12-02", "2026-12-04", people: ["m-sam", "m-alex"])])
        XCTAssertEqual(snapshot.away, "Skiurlaub · Alex, Sam")
    }

    func testWholeFamilyIsCalledFamily() {
        XCTAssertEqual(make([trip("2026-12-03", "2026-12-03", people: [])]).away, "Skiurlaub · Familie")
    }

    func testATripWithoutNameSaysAbwesend() {
        XCTAssertEqual(make([trip("2026-12-03", "2026-12-05", people: ["m-sam"], label: "")]).away, "Abwesend · Sam")
    }

    func testATripOfOtherDaysIsNotShownToday() {
        XCTAssertNil(make([trip("2026-12-04", "2026-12-06", people: ["m-sam"])]).away)
    }

    func testTheWeekShowsTheTripOnItsDays() {
        var data = CalendarData()
        data.absences = [trip("2026-12-05", "2026-12-06", people: ["m-sam"])]
        let snapshot = TodaySnapshot.makeWithWeek(calendars: [data], members: members, now: now)
        XCTAssertNil(snapshot.away)
        XCTAssertEqual(snapshot.days?.compactMap(\.away), ["Skiurlaub · Sam", "Skiurlaub · Sam"])
    }

    func testTheWeekOverviewMentionsTheTrip() {
        let snapshot = make([trip("2026-12-03", "2026-12-03", people: ["m-sam"])])
        XCTAssertEqual(snapshot.overview, "Abwesend")
    }

    func testAnUnknownPersonIsCalledJemand() {
        XCTAssertEqual(make([trip("2026-12-03", "2026-12-03", people: ["m-zed"])]).away, "Skiurlaub · jemand")
    }

    func testTickingATaskKeepsTheAwayLine() {
        var snapshot = make([trip("2026-12-03", "2026-12-03", people: ["m-sam"])])
        snapshot = snapshot.completing(taskId: "none")
        XCTAssertEqual(snapshot.away, "Skiurlaub · Sam")
    }

    func testTheAwayLineSurvivesTheTripToTheWatch() throws {
        let snapshot = make([trip("2026-12-03", "2026-12-03", people: ["m-sam"])])
        let back = try JSONDecoder().decode(TodaySnapshot.self, from: JSONEncoder().encode(snapshot))
        XCTAssertEqual(back.away, "Skiurlaub · Sam")
    }

    func testAnOldSnapshotWithoutTheFieldStillOpens() throws {
        let old = #"{"dayTitle":"Montag","madeAt":0,"entries":[],"holiday":null,"pickup":null,"cash":null}"#
        let snapshot = try JSONDecoder().decode(TodaySnapshot.self, from: Data(old.utf8))
        XCTAssertNil(snapshot.away)
    }
}
