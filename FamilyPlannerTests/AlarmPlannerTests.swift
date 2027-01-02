import XCTest
@testable import FamilyPlanner

/// "If I switch the alarm on for a dentist appointment, my phone rings an hour before. Only mine."
final class AlarmPlannerTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()

    private func moment(_ day: String, _ hour: Int, _ minute: Int = 0) -> Date {
        let start = WeekBuilder.date(fromISO: day, calendar: calendar) ?? Date()
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: start) ?? start
    }

    /// Tuesday 24 November 2026, 07:00.
    private var now: Date { moment("2026-11-24", 7) }

    private func item(
        _ id: String, on day: String, at time: TimeOfDay = .at(9, 0), for member: String? = "alex",
        alarm: Int? = 60, weekdays: Set<Weekday> = []
    ) -> StoredCalendarItem {
        StoredCalendarItem(
            id: id, title: id, note: nil, startsOn: day, time: time, weekdays: weekdays,
            assigneeId: member, assignee: member, alarmMinutes: alarm
        )
    }

    private func plan(_ data: CalendarData, for member: String = "alex", at date: Date? = nil) -> [PlannedAlarm] {
        AlarmPlanner.alarms(for: member, calendars: [data], now: date ?? now, calendar: calendar)
    }

    func testAlarmRingsTheChosenMinutesBeforeTheAppointment() {
        let alarms = plan(CalendarData(items: [item("Dentist", on: "2026-11-24", alarm: 60)]))
        XCTAssertEqual(alarms.map(\.fireAt), [moment("2026-11-24", 8)])
        XCTAssertEqual(alarms.first?.title, "Dentist um 09:00")
    }

    func testNoAlarmIsSetUnlessSwitchedOn() {
        XCTAssertTrue(plan(CalendarData(items: [item("Dentist", on: "2026-11-24", alarm: nil)])).isEmpty)
    }

    func testAlarmIsOnlyForThePersonItIsFor() {
        let data = CalendarData(items: [item("Dentist", on: "2026-11-24", for: "sam")])
        XCTAssertTrue(plan(data, for: "alex").isEmpty)
        XCTAssertEqual(plan(data, for: "sam").count, 1)
    }

    func testAnItemForNobodyRingsForNobody() {
        XCTAssertTrue(plan(CalendarData(items: [item("Party", on: "2026-11-24", for: nil)])).isEmpty)
    }

    func testAlarmsInThePastAreNotSet() {
        let data = CalendarData(items: [item("Early", on: "2026-11-24", at: .at(7, 30), alarm: 60)])
        XCTAssertTrue(plan(data).isEmpty, "06:30 is already over at 07:00")
    }

    func testOnlyTheComingWeekIsPlanned() {
        let data = CalendarData(items: [
            item("Soon", on: "2026-11-30"), item("Later", on: "2026-12-03"), item("Far", on: "2026-12-20")
        ])
        XCTAssertEqual(plan(data).map(\.key), ["Soon-2026-11-30"])
    }

    func testAWeeklyItemRingsOnEveryDay() {
        let data = CalendarData(items: [item("Club", on: "2026-11-02", weekdays: [.wednesday, .friday])])
        XCTAssertEqual(plan(data).map(\.fireAt), [moment("2026-11-25", 8), moment("2026-11-27", 8)])
    }

    func testATaskWithTimeRingsAndOneWithoutDoesNot() {
        var timed = TaskItem(id: "T1", title: "Call", assigneeId: "alex", dueOn: "2026-11-25", dueTime: "10:00",
                             due: "", status: .open)
        timed.alarmMinutes = 30
        var untimed = TaskItem(id: "T2", title: "Pay", assigneeId: "alex", dueOn: "2026-11-25", due: "", status: .open)
        untimed.alarmMinutes = 30
        let alarms = plan(CalendarData(datedTasks: [timed, untimed]))
        XCTAssertEqual(alarms.map(\.fireAt), [moment("2026-11-25", 9, 30)])
    }

    func testADoneTaskDoesNotRing() {
        var done = TaskItem(id: "T1", title: "Call", assigneeId: "alex", dueOn: "2026-11-25", dueTime: "10:00",
                            due: "", status: .done)
        done.alarmMinutes = 30
        XCTAssertTrue(plan(CalendarData(datedTasks: [done])).isEmpty)
    }

    // MARK: Pickup

    private func pickupData(driver: String?, override: PickupOverride? = nil) -> CalendarData {
        var data = CalendarData(pickups: [.wednesday: .at(15, 20)], child: PickupChild(id: "KIM", name: "Kim"))
        data.pickupAlarmMinutes = 45
        if let driver { data.pickupDrivers["2026-11-25"] = driver }
        if let override { data.pickupOverrides["2026-11-25"] = override }
        return data
    }

    func testThePersonWhoPicksUpGetsTheAlarm() {
        let alarms = plan(pickupData(driver: "alex"))
        XCTAssertEqual(alarms.map(\.fireAt), [moment("2026-11-25", 14, 35)])
        XCTAssertEqual(alarms.first?.title, "Zeit zum Losfahren: Abholung Kim um 15:20")
    }

    func testThePickupAlarmReadsEnglishInEnglish() {
        LanguageManager.shared.language = .en
        defer { LanguageManager.shared.language = .de }
        let alarms = plan(pickupData(driver: "alex"))
        XCTAssertEqual(alarms.first?.title, "Time to leave: Pickup Kim at 15:20")
    }

    func testThePersonWhoDoesNotPickUpGetsNothing() {
        XCTAssertTrue(plan(pickupData(driver: "sam")).isEmpty)
        XCTAssertTrue(plan(pickupData(driver: nil)).isEmpty)
    }

    func testChangedPickupTimeMovesTheAlarmAndACancelledPickupHasNone() {
        let moved = plan(pickupData(driver: "alex", override: .time(.at(16, 0))))
        XCTAssertEqual(moved.map(\.fireAt), [moment("2026-11-25", 15, 15)])
        XCTAssertTrue(plan(pickupData(driver: "alex", override: .cancelled)).isEmpty)
    }

    func testNoPickupAlarmWhenItIsSwitchedOff() {
        var data = pickupData(driver: "alex")
        data.pickupAlarmMinutes = nil
        XCTAssertTrue(plan(data).isEmpty)
    }

    func testNobodyKnownMeansNoAlarms() {
        XCTAssertTrue(AlarmPlanner.planned(memberId: nil, calendars: [pickupData(driver: "alex")], now: now).isEmpty)
    }
}
