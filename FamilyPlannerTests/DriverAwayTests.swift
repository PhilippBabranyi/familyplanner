import XCTest
@testable import FamilyPlanner

/// "If the person entered for the pickup is away that day, the pickup counts as open again: the bell and the
/// start screen show it, nobody gets an alarm for it, and the watch says who is away."
final class DriverAwayTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()
    private let kim = PickupChild(id: "KIM", name: "Kim")

    private struct Trip {
        let first: String
        let last: String
        let people: Set<String>

        init(_ first: String, _ last: String, _ people: Set<String>) {
            self.first = first
            self.last = last
            self.people = people
        }
    }

    /// Wednesday 25 November 2026 with a pickup at 15:20 and `driver` entered for it.
    private func data(driver: String?, away: [Trip] = []) -> CalendarData {
        var data = CalendarData(pickups: [.wednesday: .at(15, 20)], child: kim)
        if let driver { data.pickupDrivers["2026-11-25"] = driver }
        data.absences = away.enumerated().map { index, trip in
            Absence(id: "a\(index)", label: "Trip", startsOn: trip.first, endsOn: trip.last, people: trip.people)
        }
        return data
    }

    private func plan(_ data: CalendarData) -> WeekPlan {
        let start = WeekBuilder.weekStart(
            containing: WeekBuilder.date(fromISO: "2026-11-25", calendar: calendar) ?? Date(), calendar: calendar
        )
        return WeekBuilder.plan(data: data, weekStart: start, calendar: calendar)
    }

    func testAnAwayDriverMakesThePickupOpenAgain() {
        let result = plan(data(driver: "alex", away: [Trip("2026-11-24", "2026-11-26", ["alex"])]))
        XCTAssertEqual(result.pickupMark(on: .wednesday), .open)
        XCTAssertNil(result.availableDriver(on: .wednesday))
        XCTAssertEqual(result.driverByDay[.wednesday], "alex", "who was entered is still known, to say who is away")
        XCTAssertTrue(result.driverAwayDays.contains(.wednesday))
    }

    func testADriverWhoIsNotAwayStaysTheDriver() {
        let result = plan(data(driver: "alex", away: [Trip("2026-11-24", "2026-11-26", ["sam"])]))
        XCTAssertEqual(result.pickupMark(on: .wednesday), .assigned)
        XCTAssertEqual(result.availableDriver(on: .wednesday), "alex")
        XCTAssertTrue(result.driverAwayDays.isEmpty)
    }

    func testAnAbsenceOnOtherDaysChangesNothing() {
        let before = plan(data(driver: "alex", away: [Trip("2026-11-26", "2026-11-30", ["alex"])]))
        XCTAssertEqual(before.pickupMark(on: .wednesday), .assigned)
        let after = plan(data(driver: "alex", away: [Trip("2026-11-20", "2026-11-24", ["alex"])]))
        XCTAssertEqual(after.pickupMark(on: .wednesday), .assigned)
    }

    func testTheFirstAndTheLastDayOfTheAbsenceCount() {
        XCTAssertEqual(plan(data(driver: "alex", away: [Trip("2026-11-25", "2026-11-25", ["alex"])]))
            .pickupMark(on: .wednesday), .open, "a single day is enough")
        XCTAssertEqual(plan(data(driver: "alex", away: [Trip("2026-11-20", "2026-11-25", ["alex"])]))
            .pickupMark(on: .wednesday), .open, "the last day counts")
    }

    func testTheCaseOfTheIdDoesNotMatter() {
        let result = plan(data(driver: "ALEX-1", away: [Trip("2026-11-25", "2026-11-25", ["alex-1"])]))
        XCTAssertEqual(result.pickupMark(on: .wednesday), .open)
    }

    func testWhenTheWholeFamilyIsAwayThereIsNoPickupAtAll() {
        let result = plan(data(driver: "alex", away: [Trip("2026-11-24", "2026-11-26", [])]))
        XCTAssertNil(result.pickupMark(on: .wednesday), "the child is away too, so nothing is open")
    }

    func testWithoutAnyAbsenceNothingChanges() {
        XCTAssertEqual(plan(data(driver: "alex")).pickupMark(on: .wednesday), .assigned)
        XCTAssertEqual(plan(data(driver: nil)).pickupMark(on: .wednesday), .open)
    }

    func testTheAwayDriverGetsNoAlarmButSomeoneElseDoes() {
        var trip = data(driver: "alex", away: [Trip("2026-11-25", "2026-11-25", ["alex"])])
        trip.pickupAlarmMinutes = 45
        let now = WeekBuilder.date(fromISO: "2026-11-24", calendar: calendar) ?? Date()
        XCTAssertTrue(AlarmPlanner.alarms(for: "alex", calendars: [trip], now: now, calendar: calendar).isEmpty)
        trip.pickupDrivers["2026-11-25"] = "sam"
        XCTAssertEqual(AlarmPlanner.alarms(for: "sam", calendars: [trip], now: now, calendar: calendar).count, 1)
    }

    func testTheWatchSaysWhoIsAwayAndThatThePickupIsOpen() {
        var thursday = CalendarData(pickups: [.thursday: .at(15, 20)], child: kim)
        thursday.pickupDrivers["2026-12-03"] = "m-alex"
        thursday.absences = [Absence(
            id: "a", label: "Trip", startsOn: "2026-12-01", endsOn: "2026-12-05", people: ["m-alex"]
        )]
        let now = (WeekBuilder.date(fromISO: "2026-12-03", calendar: calendar) ?? Date()).addingTimeInterval(8 * 3600)
        let snapshot = TodaySnapshot.make(
            calendars: [thursday], members: [Member(id: "m-alex", name: "Alex")], now: now
        )
        XCTAssertEqual(snapshot.pickupOpen, true)
        XCTAssertEqual(snapshot.pickup, "Abholung Kim 15:20 · Alex ist abwesend, noch niemand eingetragen")
    }
}
