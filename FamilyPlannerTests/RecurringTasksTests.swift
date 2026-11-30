import XCTest
@testable import FamilyPlanner

/// Recurring tasks, in the words of the owner: every rhythm is possible, the tasks are fixed by the calendar
/// (so they are all prepared and visible in the week), the person stays but can be changed.
@MainActor
final class RecurringTasksTests: XCTestCase {
    private func series(
        rhythm: Rhythm = .weekly, weekdays: Set<Weekday> = [.thursday], day: Int? = nil, until: String? = nil
    ) -> TaskSeriesDraft {
        TaskSeriesDraft(
            id: nil, title: "Bins out", assigneeId: nil, dueTime: nil, cashCents: nil, rhythm: rhythm,
            weekdays: weekdays, dayOfMonth: day, startsOn: "2026-12-01", repeatUntil: until
        )
    }

    // MARK: Rules a series must satisfy (the database enforces the same)

    func testDailyNeedsNothingElse() {
        XCTAssertTrue(series(rhythm: .daily, weekdays: []).isValid)
    }

    func testWeeklyNeedsAtLeastOneWeekday() {
        XCTAssertFalse(series(rhythm: .weekly, weekdays: []).isValid)
        XCTAssertTrue(series(rhythm: .weekly, weekdays: [.monday, .thursday]).isValid)
    }

    func testMonthlyNeedsADayBetween1And31() {
        XCTAssertFalse(series(rhythm: .monthly, weekdays: [], day: nil).isValid)
        XCTAssertFalse(series(rhythm: .monthly, weekdays: [], day: 32).isValid)
        XCTAssertFalse(series(rhythm: .monthly, weekdays: [], day: 0).isValid)
        XCTAssertTrue(series(rhythm: .monthly, weekdays: [], day: 31).isValid)
    }

    func testEndCannotBeBeforeStart() {
        XCTAssertFalse(series(until: "2026-11-30").isValid)
        XCTAssertTrue(series(until: "2026-12-01").isValid)
    }

    func testNeedsATitle() {
        var empty = series()
        empty.title = "   "
        XCTAssertFalse(empty.isValid)
    }

    func testSummaryDescribesTheRhythm() {
        XCTAssertEqual(series(rhythm: .daily).summary, "Jeden Tag")
        XCTAssertEqual(series(weekdays: [.thursday]).summary, "Jeden Do")
        XCTAssertEqual(series(weekdays: [.thursday, .monday]).summary, "Jeden Mo und Do")
        XCTAssertEqual(series(weekdays: [.friday, .monday, .wednesday]).summary, "Jeden Mo, Mi und Fr")
        XCTAssertEqual(series(rhythm: .monthly, weekdays: [], day: 15).summary, "Jeden Monat am 15.")
    }

    func testRhythmSettingsKeepOnlyWhatTheRhythmUses() {
        var settings = RhythmSettings()
        settings.weekdays = [.monday]
        settings.dayOfMonth = 20
        var target = series()
        settings.rhythm = .weekly
        settings.fill(&target)
        XCTAssertEqual(target.weekdays, [.monday])
        XCTAssertNil(target.dayOfMonth)
        settings.rhythm = .monthly
        settings.fill(&target)
        XCTAssertEqual(target.weekdays, [])
        XCTAssertEqual(target.dayOfMonth, 20)
        settings.rhythm = .daily
        settings.fill(&target)
        XCTAssertEqual(target.weekdays, [])
        XCTAssertNil(target.dayOfMonth)
    }

    func testSettingsRestoreAnExistingSeries() {
        let settings = RhythmSettings(from: series(rhythm: .monthly, weekdays: [], day: 9, until: "2027-01-31"))
        XCTAssertEqual(settings.rhythm, .monthly)
        XCTAssertEqual(settings.dayOfMonth, 9)
        XCTAssertTrue(settings.hasEnd)
        XCTAssertEqual(FormDates.iso(settings.endDate), "2027-01-31")
    }

    // MARK: The list shows the coming week of a series, the week view shows all

    private func task(_ id: String, due: String?, series: String?) -> TaskItem {
        TaskItem(id: id, title: id, dueOn: due, due: "", status: .open, seriesId: series)
    }

    func testListHidesTasksOfASeriesBeyondTheComingWeek() {
        var board = TaskBoard(tasks: [
            task("soon", due: "2026-12-05", series: "s"),
            task("later", due: "2026-12-20", series: "s"),
            task("single", due: "2026-12-20", series: nil),
            task("nodate", due: nil, series: nil),
        ])
        board.shownUntil = "2026-12-08"
        XCTAssertEqual(board.tasks(in: .open).map(\.id), ["soon", "single", "nodate"])
        XCTAssertEqual(board.count(in: .open), 3)
        board.shownUntil = nil
        XCTAssertEqual(board.count(in: .open), 4)
    }

    func testTheListHorizonIsOneWeekAhead() {
        let tuesday = WeekBuilder.date(fromISO: "2026-12-01", calendar: WeekBuilder.calendar()) ?? Date()
        XCTAssertEqual(TasksViewModel.listHorizon(from: tuesday), "2026-12-08")
    }

    func testLoadedBoardHidesFarTasksOfASeries() async {
        let source = DemoDataSource()
        let today = WeekBuilder.date(fromISO: "2026-12-01", calendar: WeekBuilder.calendar()) ?? Date()
        let model = TasksViewModel(source: source, now: { today })
        await model.load()
        XCTAssertEqual(model.board.shownUntil, "2026-12-08")
    }

    // MARK: Saving, changing, ending

    func testSavingASeriesStoresIt() async {
        let model = TasksViewModel(source: DemoDataSource())
        var draft = series(weekdays: [.monday, .thursday])
        draft.id = "known"
        let saved = await model.saveSeries(draft)
        XCTAssertTrue(saved)
        let loaded = await model.loadSeries(id: "known")
        XCTAssertEqual(loaded, draft)
    }

    func testAnInvalidSeriesIsNotSaved() async {
        let model = TasksViewModel(source: DemoDataSource())
        let saved = await model.saveSeries(series(rhythm: .weekly, weekdays: []))
        XCTAssertFalse(saved)
    }

    func testTheTitleIsTrimmedWhenSaving() async {
        let source = DemoDataSource()
        let model = TasksViewModel(source: source)
        var draft = series()
        draft.title = "  Bins out  "
        draft.id = "known"
        _ = await model.saveSeries(draft)
        let loaded = await model.loadSeries(id: "known")
        XCTAssertEqual(loaded?.title, "Bins out")
    }

    func testAChangedSeriesReplacesTheStoredOne() async {
        let source = DemoDataSource()
        let model = TasksViewModel(source: source)
        var draft = series()
        draft.id = "known"
        _ = await model.saveSeries(draft)
        draft.assigneeId = "someone"
        _ = await model.saveSeries(draft)
        let loaded = await model.loadSeries(id: "known")
        XCTAssertEqual(loaded?.assigneeId, "someone")
    }

    func testEndingASeriesRemovesIt() async {
        let source = DemoDataSource()
        let model = TasksViewModel(source: source)
        var draft = series()
        draft.id = "known"
        _ = await model.saveSeries(draft)
        let ended = await model.deleteSeries(id: "known")
        XCTAssertTrue(ended)
        let loaded = await model.loadSeries(id: "known")
        XCTAssertNil(loaded)
    }

    func testAFailingSaveShowsAMessage() async {
        let model = TasksViewModel(source: FailingSeriesSource())
        let saved = await model.saveSeries(series())
        XCTAssertFalse(saved)
        XCTAssertEqual(model.errorMessage, "Die Wiederholung konnte nicht gespeichert werden.")
    }
}

/// A source whose series functions fail, everything else behaves like the demo.
private actor FailingSeriesSource: FamilyDataSource {
    private let demo = DemoDataSource()
    struct Failure: Error {}

    func saveTaskSeries(_ draft: TaskSeriesDraft) async throws { throw Failure() }
    func loadTaskSeries(id: String) async throws -> TaskSeriesDraft? { nil }
    func deleteTaskSeries(id: String) async throws { throw Failure() }

    func loadTasks() async throws -> TaskBoard { try await demo.loadTasks() }
    func setTaskStatus(id: String, status: TaskStatus) async throws {}
    func saveTask(_ draft: TaskDraft) async throws {}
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
