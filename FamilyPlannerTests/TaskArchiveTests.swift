import XCTest
@testable import FamilyPlanner

final class TaskArchiveTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func task(_ id: String, _ status: TaskStatus, doneDaysAgo: Double? = nil) -> TaskItem {
        var item = TaskItem(id: id, title: id, assignee: "Alex", due: "heute", status: status)
        item.doneAt = doneDaysAgo.map { now.addingTimeInterval(-$0 * 86_400) }
        return item
    }

    private func board(_ tasks: [TaskItem]) -> TaskBoard {
        var board = TaskBoard(tasks: tasks)
        board.archiveCutoff = TaskBoard.cutoff(from: now)
        return board
    }

    func testATaskDoneForMoreThanAWeekLeavesTheListsButIsKept() {
        let board = board([task("old", .done, doneDaysAgo: 8), task("fresh", .done, doneDaysAgo: 2)])
        XCTAssertEqual(board.tasks(in: .done).map(\.id), ["fresh"])
        XCTAssertEqual(board.archivedTasks.map(\.id), ["old"])
        XCTAssertEqual(board.tasks.count, 2)
    }

    func testOpenTasksAreNeverArchivedNoMatterHowOld() {
        var item = task("open", .open)
        item.doneAt = now.addingTimeInterval(-30 * 86_400)
        XCTAssertEqual(board([item]).tasks(in: .open).map(\.id), ["open"])
        XCTAssertTrue(board([item]).archivedTasks.isEmpty)
    }

    func testArchiveAllMovesEveryFinishedTaskAndNothingElse() {
        var board = board([task("a", .done, doneDaysAgo: 1), task("b", .done, doneDaysAgo: 0), task("c", .doing)])
        board.archiveDone()
        XCTAssertTrue(board.tasks(in: .done).isEmpty)
        XCTAssertEqual(Set(board.archivedTasks.map(\.id)), ["a", "b"])
        XCTAssertEqual(board.tasks(in: .doing).map(\.id), ["c"])
    }

    func testReopeningAnArchivedTaskBringsItBack() {
        var board = board([task("a", .done, doneDaysAgo: 9)])
        board.advance("a")
        XCTAssertEqual(board.tasks(in: .open).map(\.id), ["a"])
        XCTAssertTrue(board.archivedTasks.isEmpty)
    }

    func testFinishingATaskAgainStartsANewWeek() {
        var board = board([task("a", .doing)])
        board.advance("a")
        XCTAssertEqual(board.tasks(in: .done).map(\.id), ["a"])
        XCTAssertTrue(board.archivedTasks.isEmpty)
    }

    func testArchivedTasksAreNotOfferedAsFilterChips() {
        var gone = task("gone", .done, doneDaysAgo: 20)
        gone.assignee = "Sam"
        XCTAssertEqual(board([task("a", .open), gone]).filters, [.everyone, .person("Alex")])
    }

    func testTimestampsFromTheDatabaseAreRead() {
        let parsed = DatabaseDates.parse("2026-12-01T21:30:00.123456+00:00")
        XCTAssertEqual(parsed, ISO8601DateFormatter().date(from: "2026-12-01T21:30:00Z"))
        XCTAssertNil(DatabaseDates.parse("not a date"))
    }
}

@MainActor
final class TaskArchiveViewModelTests: XCTestCase {
    func testArchiveAllHidesFinishedTasksFromTheList() async {
        let model = TasksViewModel(source: DemoDataSource())
        await model.load()
        XCTAssertFalse(model.board.tasks(in: .done).isEmpty)
        await model.archiveDone()
        XCTAssertTrue(model.board.tasks(in: .done).isEmpty)
        XCTAssertFalse(model.board.archivedTasks.isEmpty)
    }

    func testAFailingArchiveRestoresTheListAndShowsAMessage() async {
        let model = TasksViewModel(source: FailingArchiveSource())
        await model.load()
        let done = model.board.tasks(in: .done).count
        await model.archiveDone()
        XCTAssertEqual(model.board.tasks(in: .done).count, done)
        XCTAssertEqual(model.errorMessage, "Das Archivieren hat nicht geklappt.")
    }
}

/// Behaves like the demo, but archiving fails.
private actor FailingArchiveSource: FamilyDataSource {
    private let demo = DemoDataSource()
    struct Failure: Error {}

    func archiveDoneTasks() async throws { throw Failure() }
    func loadTasks() async throws -> TaskBoard { try await demo.loadTasks() }
    func setTaskStatus(id: String, status: TaskStatus) async throws {}
    func saveTask(_ draft: TaskDraft) async throws {}
    func deleteTask(id: String) async throws {}
    func deleteTask(id: String) async throws {}
    func loadShoppingList() async throws -> ShoppingList { try await demo.loadShoppingList() }
    func addShoppingItem(name: String) async throws -> ShoppingItem { try await demo.addShoppingItem(name: name) }
    func setInBasket(id: String, inBasket: Bool) async throws {}
    func loadCalendar() async throws -> [CalendarData] { try await demo.loadCalendar() }
    func saveCalendarItem(_ draft: CalendarItemDraft) async throws {}
    func deleteCalendarItem(id: String) async throws {}
    func setPickupTimes(_ times: [Weekday: TimeOfDay], child: String?) async throws {}
    func setPickupDriver(day: String, memberId: String?, child: String?) async throws {}
    func setPickupOverride(day: String, override: PickupOverride?, child: String?) async throws {}
    func setPickupReminder(minutes: Int, child: String?) async throws {}
    func addHoliday(name: String, startsOn: String, endsOn: String) async throws {}
    func deleteHoliday(id: String) async throws {}
    func loadSuggestions() async throws -> [InboxSuggestion] { [] }
    func decideSuggestion(id: String, decision: SuggestionDecision) async throws {}
    func registerDevice(token: String) async throws {}
    func loadMembers() async throws -> [Member] { [] }
    func currentMemberName() async throws -> String? { nil }
}
}
