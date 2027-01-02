import XCTest
@testable import FamilyPlanner

/// A source whose first answer is slow and already old when it arrives: it was read before the change was written.
private actor SlowFirstSource: FamilyDataSource {
    private let demo = DemoDataSource()
    private var drivers: [String: String] = [:]
    private var loads = 0

    func loadTasks() async throws -> TaskBoard { try await demo.loadTasks() }
    func setTaskStatus(id: String, status: TaskStatus) async throws {}
    func saveTask(_ draft: TaskDraft) async throws {}
    func deleteTask(id: String) async throws {}
    func loadCalendar() async throws -> [CalendarData] {
        loads += 1
        var data = try await demo.loadCalendar().first ?? CalendarData()
        data.pickupDrivers = drivers
        if loads == 1 { try await Task.sleep(for: .milliseconds(400)) }
        return [data]
    }
    func saveCalendarItem(_ draft: CalendarItemDraft) async throws {}
    func deleteCalendarItem(id: String) async throws {}
    func setPickupTimes(_ times: [Weekday: TimeOfDay], child: String?) async throws {}
    func setPickupDriver(day: String, memberId: String?, child: String?) async throws { drivers[day] = memberId }
    func setPickupOverride(day: String, override: PickupOverride?, child: String?) async throws {}
    func setPickupReminder(minutes: Int, child: String?) async throws {}
    func addHoliday(name: String, startsOn: String, endsOn: String) async throws {}
    func deleteHoliday(id: String) async throws {}
    func loadSuggestions() async throws -> [InboxSuggestion] { [] }
    func decideSuggestion(id: String, decision: SuggestionDecision) async throws {}
    func registerDevice(token: String, language: String) async throws {}
    func loadMembers() async throws -> [Member] { try await demo.loadMembers() }
    func currentMemberName() async throws -> String? { "Alex" }
}

/// "I choose who picks up, and the row and the red mark on the day must change at once, not after pulling down."
@MainActor
final class WeekFreshAfterChangeTests: XCTestCase {
    func testAnOlderSlowAnswerDoesNotBringBackTheStateBeforeTheChoice() async throws {
        let date = try XCTUnwrap(WeekBuilder.date(fromISO: "2026-11-26", calendar: WeekBuilder.calendar()))
        let model = WeekViewModel(source: SlowFirstSource(), now: date)
        let slow = Task { await model.load() }
        try await Task.sleep(for: .milliseconds(50))
        let saved = await model.setPickupDriver(dayText: "2026-11-27", memberId: "M-1")
        XCTAssertTrue(saved)
        await slow.value
        XCTAssertEqual(model.calendars.first?.pickupDrivers["2026-11-27"], "M-1", "the old answer came last and won")
    }

    func testTheNewestAnswerIsTheOneThatStays() async throws {
        let date = try XCTUnwrap(WeekBuilder.date(fromISO: "2026-11-26", calendar: WeekBuilder.calendar()))
        let model = WeekViewModel(source: SlowFirstSource(), now: date)
        await model.load()
        _ = await model.setPickupDriver(dayText: "2026-11-27", memberId: "M-2")
        _ = await model.setPickupDriver(dayText: "2026-11-27", memberId: nil)
        XCTAssertNil(model.calendars.first?.pickupDrivers["2026-11-27"])
    }
}
