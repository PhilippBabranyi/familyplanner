import XCTest
@testable import FamilyPlanner

/// "On the watch I can look at the coming days, not only at today."
final class WatchWeekTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()
    // 2026-12-03 is a Thursday.
    private var thursday: Date {
        WeekBuilder.date(fromISO: "2026-12-03", calendar: calendar)?.addingTimeInterval(8 * 3600) ?? Date()
    }

    private func data() -> CalendarData {
        var data = CalendarData()
        data.items = [
            StoredCalendarItem(id: "a", title: "Schwimmen", startsOn: "2026-12-03", time: .at(9, 0)),
            StoredCalendarItem(id: "b", title: "Zahnarzt", startsOn: "2026-12-04", time: .at(10, 30)),
            StoredCalendarItem(id: "c", title: "Klavier", startsOn: "2026-12-08", time: .at(7, 30))
        ]
        data.pickups = [.friday: .at(15, 20)]
        data.child = PickupChild(id: "K", name: "Kim")
        return data
    }

    private func snapshot() -> TodaySnapshot {
        TodaySnapshot.makeWithWeek(calendars: [data()], members: [], now: thursday)
    }

    func testTheFollowingSixDaysComeAfterToday() {
        let days = snapshot().days ?? []
        XCTAssertEqual(days.count, 6)
        XCTAssertTrue(days[0].dayTitle.hasPrefix("Freitag"))
        XCTAssertTrue(days[5].dayTitle.hasPrefix("Mittwoch"))
    }

    func testEachDayHasItsOwnEntries() {
        let days = snapshot().days ?? []
        XCTAssertEqual(days[0].entries.map(\.title), ["Zahnarzt"])
        XCTAssertEqual(days[4].entries.map(\.title), ["Klavier"])
        XCTAssertEqual(snapshot().entries.map(\.title), ["Schwimmen"])
    }

    func testThePickupOfTomorrowIsThere() {
        let friday = (snapshot().days ?? [])[0]
        XCTAssertEqual(friday.pickup?.contains("15:20"), true)
        XCTAssertEqual(friday.pickupOpen, true)
    }

    func testTheDaysDoNotCarryDaysOfTheirOwn() {
        XCTAssertTrue((snapshot().days ?? []).allSatisfy { $0.days == nil })
    }

    func testAnOldSnapshotWithoutDaysCanStillBeRead() throws {
        let old = TodaySnapshot.make(calendars: [data()], members: [], now: thursday)
        let encoded = try JSONEncoder().encode(old)
        let decoded = try JSONDecoder().decode(TodaySnapshot.self, from: encoded)
        XCTAssertNil(decoded.days)
    }

    func testTickingATaskKeepsTheDays() {
        let completed = snapshot().completing(taskId: "none")
        XCTAssertEqual(completed.days?.count, 6)
    }

    func testTheListTitleIsShort() {
        let friday = (snapshot().days ?? [])[0]
        XCTAssertEqual(friday.listTitle, "Fr 4.")
    }

    func testTheOverviewSaysWhatIsOnTheDay() {
        let days = snapshot().days ?? []
        XCTAssertEqual(days[0].overview, "1 Eintrag · Abholung")
        XCTAssertEqual(days[1].overview, "Nichts geplant")
        XCTAssertEqual(days[4].overview, "1 Eintrag")
    }
}
