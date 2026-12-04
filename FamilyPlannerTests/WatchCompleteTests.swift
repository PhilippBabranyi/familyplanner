import XCTest
@testable import FamilyPlanner

/// "On the watch I tap a task and it is done, on the phone and for everybody."
@MainActor
final class WatchCompleteTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()
    private var now: Date {
        WeekBuilder.date(fromISO: "2026-12-03", calendar: calendar)?.addingTimeInterval(8 * 3600) ?? Date()
    }

    private func task(_ id: String, _ title: String, who: String? = nil) -> TaskItem {
        TaskItem(
            id: id, title: title, assignee: who, assigneeId: nil, dueOn: "2026-12-03", dueTime: nil,
            due: "heute", status: .open, cashCents: nil, source: nil, seriesId: nil, alarmMinutes: nil, doneAt: nil
        )
    }

    private func snapshot(_ data: CalendarData, members: [Member] = []) -> TodaySnapshot {
        TodaySnapshot.make(calendars: [data], members: members, now: now)
    }

    // MARK: The message from the watch

    func testTheWatchCommandSurvivesTheTrip() {
        let command = WatchCommand.completeTask(id: "t1")
        XCTAssertEqual(WatchCommand(userInfo: command.userInfo), command)
    }

    func testUnknownOrBrokenMessagesAreIgnored() {
        XCTAssertNil(WatchCommand(userInfo: [:]))
        XCTAssertNil(WatchCommand(userInfo: ["command": "format-disk"]))
        XCTAssertNil(WatchCommand(userInfo: ["command": "completeTask"]))
        XCTAssertNil(WatchCommand(userInfo: ["command": "completeTask", "id": ""]))
    }

    // MARK: What the watch knows about a task

    func testTasksCarryTheirIdAndAppointmentsDoNot() {
        var data = CalendarData()
        data.datedTasks = [task("t1", "Brotdose")]
        data.items = [StoredCalendarItem(id: "a", title: "Schwimmen", startsOn: "2026-12-03", time: .at(9, 0))]
        let entries = snapshot(data).entries
        XCTAssertEqual(entries.first { $0.title == "Brotdose" }?.taskId, "t1")
        XCTAssertNil(entries.first { $0.title == "Schwimmen" }?.taskId)
    }

    func testTappingATaskMarksOnlyThatTaskAsDone() {
        var data = CalendarData()
        data.datedTasks = [task("t1", "Brotdose"), task("t2", "Turnbeutel")]
        let after = snapshot(data).completing(taskId: "t1")
        XCTAssertEqual(after.entries.first { $0.taskId == "t1" }?.isDone, true)
        XCTAssertEqual(after.entries.first { $0.taskId == "t2" }?.isDone, false)
    }

    func testCompletingAnUnknownTaskChangesNothing() {
        var data = CalendarData()
        data.datedTasks = [task("t1", "Brotdose")]
        let before = snapshot(data)
        XCTAssertEqual(before.completing(taskId: "nope"), before)
    }

    // MARK: Look

    func testPickupWithNobodyEnteredIsFlaggedOpen() {
        var data = CalendarData()
        data.pickups = [.thursday: .at(15, 20)]
        XCTAssertEqual(snapshot(data).pickupOpen, true)
        data.pickupDrivers = ["2026-12-03": "m-sam"]
        XCTAssertNotEqual(snapshot(data, members: [Member(id: "m-sam", name: "Sam")]).pickupOpen, true)
    }

    func testEntriesForAPersonCarryThatPersonsColour() {
        var data = CalendarData()
        data.datedTasks = [task("t1", "Brotdose", who: "Sam"), task("t2", "Alle", who: nil)]
        let entries = snapshot(data).entries
        XCTAssertEqual(entries.first { $0.taskId == "t1" }?.colorIndex, AssigneePalette.index(for: "Sam"))
        XCTAssertNil(entries.first { $0.taskId == "t2" }?.colorIndex)
    }

    // MARK: The phone does it

    func testMarkingATaskDoneFromTheWatchFinishesItAndRefreshesTheWeek() async {
        let model = TasksViewModel(source: DemoDataSource())
        await model.load()
        var told = 0
        model.afterChange = { told += 1 }
        let id = model.board.tasks.first { $0.status != .done }?.id ?? ""
        let done = await model.markDone(id: id)
        XCTAssertTrue(done)
        XCTAssertEqual(model.board.tasks.first { $0.id == id }?.status, .done)
        XCTAssertEqual(told, 1)
    }

    func testAFailedSaveFromTheWatchChangesNothing() async {
        let model = TasksViewModel(source: ReadOnlySource())
        await model.load()
        var told = 0
        model.afterChange = { told += 1 }
        let id = model.board.tasks.first { $0.status != .done }?.id ?? ""
        let done = await model.markDone(id: id)
        XCTAssertFalse(done)
        XCTAssertEqual(told, 0)
    }
}

/// "If the phone could not save the tap right away, it tries again later instead of losing it."
final class WatchCommandQueueTests: XCTestCase {
    private func queue() -> WatchCommandQueue {
        let suite = "watch-queue-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        return WatchCommandQueue(defaults: defaults)
    }

    func testCommandsThatFailStayInTheQueueForLater() async {
        let queue = queue()
        queue.add(.completeTask(id: "a"))
        queue.add(.completeTask(id: "b"))
        await queue.drain { $0 == .completeTask(id: "a") }
        XCTAssertEqual(queue.pending, [.completeTask(id: "b")])
    }

    func testTheSameTapTwiceIsOnlyKeptOnce() {
        let queue = queue()
        queue.add(.completeTask(id: "a"))
        queue.add(.completeTask(id: "a"))
        XCTAssertEqual(queue.pending.count, 1)
    }

    func testDrainingAnEmptyQueueDoesNothing() async {
        var calls = 0
        await queue().drain { _ in calls += 1; return true }
        XCTAssertEqual(calls, 0)
    }
}
