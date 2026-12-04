import XCTest
@testable import FamilyPlanner

private final class StatusCenter: AlarmCenter {
    var allowed = true
    func requestPermission() async -> Bool { allowed }
    func schedule(id: UUID, title: String, at date: Date) async throws {}
    func cancel(id: UUID) async {}
}

/// "If an alarm did not ring, the diagnosis page tells me whether alarms are allowed and which ones are set."
final class AlarmStatusTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    private func defaults() -> UserDefaults {
        let suite = "alarm-status-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    private func alarm(_ key: String, plusHours hours: Double) -> PlannedAlarm {
        PlannedAlarm(key: key, fireAt: base.addingTimeInterval(hours * 3600), title: key)
    }

    func testStatusCountsTheSetAlarmsAndNamesTheNextOne() async {
        let store = defaults()
        let scheduler = AlarmScheduler(center: StatusCenter(), defaults: store)
        await scheduler.sync([alarm("a", plusHours: 5), alarm("b", plusHours: 2)])
        let status = AlarmScheduler.status(defaults: store, now: base)
        XCTAssertEqual(status.permission, .allowed)
        XCTAssertEqual(status.count, 2)
        XCTAssertEqual(status.next, base.addingTimeInterval(2 * 3600))
    }

    func testStatusSaysWhenAlarmsAreNotAllowed() async {
        let store = defaults()
        let center = StatusCenter()
        center.allowed = false
        await AlarmScheduler(center: center, defaults: store).sync([alarm("a", plusHours: 1)])
        let status = AlarmScheduler.status(defaults: store, now: base)
        XCTAssertEqual(status.permission, .denied)
        XCTAssertEqual(status.count, 0)
    }

    func testNothingPlannedAndNeverAskedIsNotAProblem() async {
        let store = defaults()
        await AlarmScheduler(center: StatusCenter(), defaults: store).sync([])
        XCTAssertEqual(AlarmScheduler.status(defaults: store, now: base).permission, .notAsked)
    }

    func testAlarmsInThePastAreNotCounted() async {
        let store = defaults()
        await AlarmScheduler(center: StatusCenter(), defaults: store).sync([alarm("a", plusHours: 1)])
        let later = base.addingTimeInterval(3 * 3600)
        XCTAssertEqual(AlarmScheduler.status(defaults: store, now: later).count, 0)
    }

    func testDiagnosisShowsTheAlarmState() {
        func line(_ status: AlarmStatus?) -> DiagnosisLine? {
            DiagnosisReport(
                appVersion: "1", lastSync: nil, pushAllowed: true, pushRegisteredAt: nil, digest: nil,
                alarm: status, now: base
            ).lines.first { $0.title == "Wecker" }
        }
        XCTAssertEqual(line(nil)?.level, .warning)
        XCTAssertEqual(line(AlarmStatus(permission: .denied, count: 0, next: nil))?.level, .warning)
        let none = line(AlarmStatus(permission: .allowed, count: 0, next: nil))
        XCTAssertEqual(none?.value, "Erlaubt · keiner gestellt")
        let set = line(AlarmStatus(permission: .allowed, count: 2, next: base.addingTimeInterval(3600)))
        XCTAssertEqual(set?.level, .good)
        XCTAssertTrue(set?.value.hasPrefix("Erlaubt · 2 gestellt") == true)
    }

    func testAnAlarmCanRingAtTheTimeItself() {
        XCTAssertEqual(AlarmFields.label(minutes: 0), "Zur Uhrzeit")
        XCTAssertEqual(AlarmFields.label(minutes: 5), "5 Minuten vorher")
        XCTAssertEqual(AlarmFields.range.lowerBound, 0)
    }

    func testAnAppointmentAlarmAtZeroRingsExactlyAtTheStart() {
        let calendar = WeekBuilder.calendar()
        let day = WeekBuilder.date(fromISO: "2026-12-04", calendar: calendar) ?? Date()
        let start = calendar.date(bySettingHour: 7, minute: 0, second: 0, of: day) ?? day
        var data = CalendarData()
        data.items = [StoredCalendarItem(
            id: "a", title: "Termin", note: nil, startsOn: "2026-12-04", time: .at(7, 20),
            assigneeId: "alex", assignee: "Alex", alarmMinutes: 0
        )]
        let alarms = AlarmPlanner.alarms(for: "alex", calendars: [data], now: start, calendar: calendar)
        XCTAssertEqual(alarms.map(\.fireAt), [calendar.date(bySettingHour: 7, minute: 20, second: 0, of: day)])
    }
}
