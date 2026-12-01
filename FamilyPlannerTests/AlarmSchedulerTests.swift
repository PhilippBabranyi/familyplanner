import XCTest
@testable import FamilyPlanner

private final class FakeAlarmCenter: AlarmCenter {
    var allowed = true
    var permissionAsked = 0
    var scheduled: [UUID: (title: String, date: Date)] = [:]
    var cancelled: [UUID] = []

    func requestPermission() async -> Bool {
        permissionAsked += 1
        return allowed
    }

    func schedule(id: UUID, title: String, at date: Date) async throws {
        scheduled[id] = (title, date)
    }

    func cancel(id: UUID) async {
        cancelled.append(id)
        scheduled[id] = nil
    }
}

final class AlarmSchedulerTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeScheduler(_ center: FakeAlarmCenter) -> AlarmScheduler {
        let suite = "alarm-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        return AlarmScheduler(center: center, defaults: defaults)
    }

    private func alarm(_ key: String, plusHours hours: Double = 1, title: String = "T") -> PlannedAlarm {
        PlannedAlarm(key: key, fireAt: base.addingTimeInterval(hours * 3600), title: title)
    }

    func testPlannedAlarmsAreSet() async {
        let center = FakeAlarmCenter()
        await makeScheduler(center).sync([alarm("a"), alarm("b", plusHours: 2)])
        XCTAssertEqual(center.scheduled.count, 2)
    }

    func testSyncingTheSameAlarmsAgainSetsNothingTwice() async {
        let center = FakeAlarmCenter()
        let scheduler = makeScheduler(center)
        await scheduler.sync([alarm("a")])
        await scheduler.sync([alarm("a")])
        XCTAssertEqual(center.scheduled.count, 1)
        XCTAssertTrue(center.cancelled.isEmpty)
    }

    func testAChangedTimeReplacesTheOldAlarm() async {
        let center = FakeAlarmCenter()
        let scheduler = makeScheduler(center)
        await scheduler.sync([alarm("a", plusHours: 1)])
        await scheduler.sync([alarm("a", plusHours: 3)])
        XCTAssertEqual(center.cancelled.count, 1)
        XCTAssertEqual(center.scheduled.values.map(\.date), [base.addingTimeInterval(3 * 3600)])
    }

    func testAnAlarmThatIsNoLongerPlannedIsRemoved() async {
        let center = FakeAlarmCenter()
        let scheduler = makeScheduler(center)
        await scheduler.sync([alarm("a"), alarm("b")])
        await scheduler.sync([alarm("b")])
        XCTAssertEqual(center.scheduled.count, 1)
        XCTAssertEqual(scheduler.scheduledKeys, ["b"])
    }

    func testWithoutAnythingToSetThePermissionIsNotAsked() async {
        let center = FakeAlarmCenter()
        await makeScheduler(center).sync([])
        XCTAssertEqual(center.permissionAsked, 0)
    }

    func testWithoutPermissionNothingIsSetAndItIsTriedAgainLater() async {
        let center = FakeAlarmCenter()
        center.allowed = false
        let scheduler = makeScheduler(center)
        await scheduler.sync([alarm("a")])
        XCTAssertTrue(center.scheduled.isEmpty)
        XCTAssertTrue(scheduler.scheduledKeys.isEmpty)

        center.allowed = true
        await scheduler.sync([alarm("a")])
        XCTAssertEqual(center.scheduled.count, 1)
    }
}

final class AlarmFieldsTests: XCTestCase {
    func testOnlyPeopleWithAnAccountCanBeRungFor() {
        XCTAssertTrue(AlarmFields.ringsFor("5B1C-ACCOUNT"))
        XCTAssertFalse(AlarmFields.ringsFor("person:kim"))
        XCTAssertFalse(AlarmFields.ringsFor(nil))
    }

    func testLeadTimeIsShownInPlainWords() {
        XCTAssertEqual(AlarmFields.text(minutes: 60), "60 Minuten")
        XCTAssertEqual(AlarmFields.text(minutes: 45), "45 Minuten")
        XCTAssertEqual(AlarmFields.text(minutes: 120), "2 Stunden")
        XCTAssertEqual(AlarmFields.text(minutes: 90), "1 Stunde 30 Minuten")
    }

    func testTheDefaultIsSixtyMinutes() {
        XCTAssertEqual(AlarmFields.defaultMinutes, 60)
    }
}

@MainActor
final class AlarmSavingTests: XCTestCase {
    func testAnAlarmOnAnItemIsKeptWithTheItem() async throws {
        let source = DemoDataSource()
        let draft = CalendarItemDraft(
            id: nil, title: "Dentist", note: "", startsOn: "2026-11-25", time: .at(9, 0), weekdays: [],
            skipHolidays: false, assigneeId: "Alex", alarmMinutes: 60
        )
        try await source.saveCalendarItem(draft)
        let stored = try await source.loadCalendar().first?.items.first { $0.title == "Dentist" }
        XCTAssertEqual(stored?.alarmMinutes, 60)
    }

    func testAnAlarmOnATaskIsKeptWithTheTask() async throws {
        let source = DemoDataSource()
        try await source.saveTask(TaskDraft(
            id: nil, title: "Call", assigneeId: "Alex", dueOn: "2026-11-25", dueTime: "10:00", alarmMinutes: 30
        ))
        let board = try await source.loadTasks()
        XCTAssertEqual(board.tasks.first { $0.title == "Call" }?.alarmMinutes, 30)
    }

    func testThePickupAlarmCanBeSetAndSwitchedOff() async {
        let model = WeekViewModel(source: DemoDataSource())
        await model.load()
        let setOn = await model.savePickupAlarm(minutes: 45)
        XCTAssertTrue(setOn)
        XCTAssertEqual(model.data.pickupAlarmMinutes, 45)
        let setOff = await model.savePickupAlarm(minutes: nil)
        XCTAssertTrue(setOff)
        XCTAssertNil(model.data.pickupAlarmMinutes)
    }

    func testLoadingTheWeekHandsDataAndPersonToTheAlarms() async {
        let model = WeekViewModel(source: DemoDataSource())
        var handed: (count: Int, member: String?)?
        model.afterLoad = { calendars, member, _ in handed = (calendars.count, member) }
        await model.load()
        XCTAssertEqual(handed?.count, 1)
        XCTAssertEqual(handed?.member, "Alex")
    }
}
