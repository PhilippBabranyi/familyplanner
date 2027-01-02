import Foundation

/// True for errors that only say "this request was cancelled", which must not show an error banner.
func isCancellation(_ error: Error) -> Bool {
    error is CancellationError || (error as? URLError)?.code == .cancelled
}

@MainActor
final class TasksViewModel: ObservableObject {
    @Published private(set) var board = TaskBoard(tasks: [])
    @Published private(set) var errorMessage: String?
    @Published private(set) var isLoading = false
    /// True as soon as the board has been filled once (kept answers or server). The empty-list texts wait for it, but
    /// not for every later reload: otherwise they appear after each reload and push everything below down.
    @Published private(set) var hasLoaded = false
    /// Display name of the signed-in person: their list comes first on the tasks page.
    @Published private(set) var myName: String?
    /// Title of the task that was just deleted, as long as it can still be taken back.
    @Published var undoOffer: String?
    var undoDraft: TaskDraft?

    let source: FamilyDataSource
    private let now: () -> Date
    /// Called after a task was saved or deleted, so that other screens (the week and its alarms) refresh at once.
    var afterChange: (() async -> Void)?

    init(source: FamilyDataSource, now: @escaping () -> Date = Date.init) {
        self.source = source
        self.now = now
    }

    /// Tasks of a recurring series are listed for this many days ahead; the week view shows all of them.
    static let seriesListDays = 7

    /// The last day (`yyyy-MM-dd`) up to which tasks of a series are listed, counted from `date`.
    static func listHorizon(from date: Date) -> String {
        let calendar = WeekBuilder.calendar()
        let end = calendar.date(byAdding: .day, value: seriesListDays, to: date) ?? date
        return WeekBuilder.isoString(end, calendar: calendar)
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            var loaded = try await source.loadTasks()
            loaded.shownUntil = Self.listHorizon(from: now())
            loaded.archiveCutoff = TaskBoard.cutoff(from: now())
            // The name decides the order of the lists ("du" first): ask for it before showing the board, so that the
            // lists are not shuffled a moment after they appeared.
            if let name = try? await source.currentMemberName() { myName = name }
            board = loaded
            hasLoaded = true
            errorMessage = nil
        } catch {
            // A request that was cancelled (the view went away, a newer load started) is not an error.
            if isCancellation(error) { return }
            errorMessage = MissingMigration.message(tr(
                "Aufgaben konnten nicht geladen werden.",
                "The tasks could not be loaded."
            ), error: error)
        }
    }

    /// Fills the tasks from the answers kept on the phone, before the real load has asked the server.
    func loadFromCache() async {
        guard board.tasks.isEmpty, !isLoading else { return }
        guard var kept = try? await CacheFirst.run({ try await source.loadTasks() }), board.tasks.isEmpty,
              !isLoading else { return }
        kept.shownUntil = Self.listHorizon(from: now())
        kept.archiveCutoff = TaskBoard.cutoff(from: now())
        if myName == nil, let name = try? await CacheFirst.run({ try await source.currentMemberName() }) {
            myName = name
        }
        board = kept
        hasLoaded = true
    }

    func members() async -> [Member] {
        (try? await source.loadMembers()) ?? []
    }

    func perform(
        _ failure: String,
        _ action: (FamilyDataSource) async throws -> Void
    ) async -> Bool {
        do {
            try await action(source)
        } catch {
            errorMessage = failure
            return false
        }
        await load()
        await afterChange?()
        return true
    }

    /// Finishes a running task right away and undoes that if saving fails.
    func complete(_ id: String) async {
        guard board.tasks.contains(where: { $0.id == id }) else { return }
        let previous = board
        board.complete(id, at: now())
        do {
            try await source.setTaskStatus(id: id, status: .done)
            errorMessage = nil
        } catch {
            board = previous
            errorMessage = tr("Die Änderung konnte nicht gespeichert werden.", "The change could not be saved.")
            return
        }
        // Home and the week show the task too.
        await afterChange?()
    }

    /// Moves the task to its next status right away and undoes that if saving fails.
    func advance(_ id: String) async {
        guard let task = board.tasks.first(where: { $0.id == id }) else { return }
        let previous = board
        board.advance(id)
        do {
            try await source.setTaskStatus(id: id, status: task.status.next)
            errorMessage = nil
        } catch {
            board = previous
            errorMessage = tr("Die Änderung konnte nicht gespeichert werden.", "The change could not be saved.")
        }
    }
}

extension TasksViewModel {
    /// Archives all finished tasks. The list updates at once and is restored if saving fails.
    func archiveDone() async {
        let previous = board
        board.archiveDone()
        do {
            try await source.archiveDoneTasks()
            errorMessage = nil
        } catch {
            board = previous
            errorMessage = tr("Das Archivieren hat nicht geklappt.", "Archiving didn't work.")
        }
    }
}

extension TasksViewModel {
    /// Saves a new or edited task. Returns false (and shows a message) if saving failed.
    func save(_ draft: TaskDraft) async -> Bool {
        let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return false }
        var clean = draft
        clean.title = title
        return await perform(tr(
            "Die Aufgabe konnte nicht gespeichert werden.",
            "The task could not be saved."
        )) { try await $0.saveTask(clean) }
    }

    /// Finishes the task (used when it is ticked off on the watch).
    func markDone(id: String) async -> Bool {
        await perform(tr("Die Änderung konnte nicht gespeichert werden.", "The change could not be saved.")) {
            try await $0.setTaskStatus(id: id, status: .done)
        }
    }

    func delete(id: String) async -> Bool {
        let removed = board.tasks.first { $0.id == id }
        let deleted = await perform(tr(
            "Die Aufgabe konnte nicht gelöscht werden.",
            "The task could not be deleted."
        )) { try await $0.deleteTask(id: id) }
        if deleted, let removed { offerUndo(of: removed) }
        return deleted
    }
}

@MainActor
final class WeekViewModel: ObservableObject {
    /// One entry per child with a pickup; the items and holidays are the same in all of them.
    @Published private(set) var calendars = [CalendarData()]
    @Published private(set) var memberName: String?
    /// Family members with an account: they can be entered as the person who picks up.
    @Published private(set) var accounts: [Member] = []
    /// The technical reason of the last failed write, shown next to `errorMessage` in the dialogs.
    @Published private(set) var errorDetail: String?
    /// When the calendar was last loaded successfully (shown on the diagnosis page).
    private(set) var lastLoadedAt: Date?
    /// Called after every successful load with the loaded data and the signed-in member; sets the alarms.
    var afterLoad: (([CalendarData], String?, Date) async -> Void)?
    /// A short confirmation after a successful save ("Gespeichert").
    @Published private(set) var savedNotice: String?
    /// A day the week view should select, set by a tap on a notification and taken over by the view.
    @Published private(set) var focusedDay: Weekday?
    @Published private(set) var errorMessage: String?
    /// Title of the entry that was just deleted, as long as it can still be taken back.
    @Published var undoOffer: String?
    var undoDraft: CalendarItemDraft?

    /// The week of today. Today's screen and the pickup logic always work on this week.
    @Published private(set) var weekStart: Date
    /// The week the week screen currently shows; the person can leave the current week.
    @Published private(set) var shownWeekStart: Date
    /// The day that is marked on the week page, nil before it was opened. A new appointment begins with it.
    var shownDay: Date?
    /// The day the app treats as today; `rollOver` moves it on when the app stays open overnight.
    @Published private(set) var today: Date
    /// The current time for `rollOver`. Nil (previews, tests): today stays as given.
    let clock: (() -> Date)?
    let source: FamilyDataSource
    let calendar = WeekBuilder.calendar()
    private var running: Task<Void, Never>?
    /// Changes made so far, and how many there were when the running load started.
    private var changes = 0
    private var runningAfterChange = 0

    init(source: FamilyDataSource, now: Date = Date(), clock: (() -> Date)? = nil) {
        self.source = source
        self.clock = clock
        self.today = now
        let start = WeekBuilder.weekStart(containing: now, calendar: WeekBuilder.calendar())
        self.weekStart = start
        self.shownWeekStart = start
    }

    /// Moves "today" on if the day changed (app left open overnight). Whoever looked at the current week still does.
    func rollOver() {
        guard let now = clock?(), !calendar.isDate(now, inSameDayAs: today) else { return }
        let follows = shownWeekStart == weekStart
        today = now
        weekStart = WeekBuilder.weekStart(containing: now, calendar: calendar)
        if follows { shownWeekStart = weekStart }
    }

    var isShowingCurrentWeek: Bool { shownWeekStart == weekStart }

    /// Whole weeks between the current week and the shown one (negative: in the past).
    var shownWeekOffset: Int {
        let days = calendar.dateComponents([.day], from: weekStart, to: shownWeekStart).day ?? 0
        return Int((Double(days) / 7).rounded())
    }

    func showWeek(offsetBy weeks: Int) {
        if let next = calendar.date(byAdding: .day, value: 7 * weeks, to: shownWeekStart) {
            shownWeekStart = next
        }
    }

    func showWeek(containing date: Date) {
        shownWeekStart = WeekBuilder.weekStart(containing: date, calendar: calendar)
    }

    /// Shows the week of `date` and asks the week view to select that day.
    func focus(on date: Date) {
        showWeek(containing: date)
        let number = calendar.component(.weekday, from: date)
        focusedDay = Weekday(rawValue: (number + 5) % 7 + 1)
    }

    /// The requested day, once: the view calls this and the request is gone.
    func takeFocusedDay() -> Weekday? {
        defer { focusedDay = nil }
        return focusedDay
    }

    func showCurrentWeek() {
        shownWeekStart = weekStart
    }

    func shownDate(of day: Weekday) -> Date {
        WeekBuilder.date(of: day, weekStart: shownWeekStart, calendar: calendar)
    }

    func shownDayNumber(_ day: Weekday) -> Int {
        calendar.component(.day, from: shownDate(of: day))
    }

    var todayWeekday: Weekday {
        WeekBuilder.weekday(of: today, calendar: calendar)
    }

    func date(of day: Weekday) -> Date {
        WeekBuilder.date(of: day, weekStart: weekStart, calendar: calendar)
    }

    func dayNumber(_ day: Weekday) -> Int {
        calendar.component(.day, from: date(of: day))
    }

    /// Loads the week. A load that is already running (the app asks twice when it opens) is joined, not repeated;
    /// after a change a new one always starts.
    func load() async {
        rollOver()
        if let running, runningAfterChange == changes {
            await running.value
            return
        }
        let task = Task { await self.performLoad() }
        running = task
        runningAfterChange = changes
        await task.value
        if running == task { running = nil }
    }

    /// Fills the week from the answers kept on the phone, before the real load has asked the server. Silent:
    /// nothing kept means nothing happens, and it never overwrites what a real load has brought already.
    func loadFromCache() async {
        guard lastLoadedAt == nil else { return }
        await CacheFirst.run { await performLoad(fromCache: true) }
    }

    private func performLoad(fromCache: Bool = false) async {
        // Everything is asked for at the same time. The name is applied first and on its own, so that the greeting
        // does not depend on the calendar.
        async let nameRequest = try? await source.currentMemberName()
        async let membersRequest = try? await source.loadMembers()
        async let memberIdRequest = try? await source.currentMemberId()
        async let calendarRequest = source.loadCalendar()
        if let name = await nameRequest { memberName = name }
        if let members = await membersRequest {
            accounts = members.filter { $0.personId == nil }
            AssigneePalette.setRoster(members)
        }
        do {
            let loaded = try await calendarRequest
            if fromCache {
                if lastLoadedAt == nil { calendars = loaded.isEmpty ? [CalendarData()] : loaded }
                return
            }
            calendars = loaded.isEmpty ? [CalendarData()] : loaded
            lastLoadedAt = Date()
            errorMessage = nil
            await afterLoad?(calendars, await memberIdRequest ?? nil, Date())
        } catch {
            // A request that was cancelled (the view went away, a newer load started) is not an error.
            if isCancellation(error) || fromCache { return }
            errorMessage = MissingMigration.message(tr(
                "Der Wochenplan konnte nicht geladen werden.",
                "The week could not be loaded."
            ), error: error)
        }
    }

    func save(_ draft: CalendarItemDraft) async -> Bool {
        let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return false }
        var clean = draft
        clean.title = title
        return await change(tr(
            "Der Termin konnte nicht gespeichert werden.",
            "The appointment could not be saved."
        )) { try await $0.saveCalendarItem(clean) }
    }

    func deleteItem(id: String) async -> Bool {
        let removed = storedItem(id: id)
        let deleted = await change(tr(
            "Der Termin konnte nicht gelöscht werden.",
            "The appointment could not be deleted."
        )) {
            try await $0.deleteCalendarItem(id: id)
        }
        if deleted, let removed { offerUndo(of: removed) }
        return deleted
    }

    func addHoliday(name: String, startsOn: String, endsOn: String) async -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, startsOn <= endsOn else { return false }
        return await change(tr("Die Ferien konnten nicht gespeichert werden.", "The holidays could not be saved.")) {
            try await $0.addHoliday(name: trimmed, startsOn: startsOn, endsOn: endsOn)
        }
    }

    func deleteHoliday(id: String) async -> Bool {
        await change(tr(
            "Die Ferien konnten nicht gelöscht werden.",
            "The holidays could not be deleted."
        )) { try await $0.deleteHoliday(id: id) }
    }

    /// Removes the messages of the last save, before a new one starts.
    func clearMessages() {
        errorMessage = nil
        errorDetail = nil
    }

    /// Shows "Gespeichert" for a moment.
    func announceSaved() {
        savedNotice = "Gespeichert"
        Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            savedNotice = nil
        }
    }

    static func detail(of error: Error) -> String {
        String(String(describing: error).prefix(300))
    }

    /// Runs a write, then reloads. Shows `failure` and returns false if the write fails.
    func change(
        _ failure: String,
        _ action: (FamilyDataSource) async throws -> Void
    ) async -> Bool {
        do {
            try await action(source)
        } catch {
            errorMessage = MissingMigration.message(failure, error: error)
            errorDetail = Self.detail(of: error)
            return false
        }
        errorDetail = nil
        changes += 1
        await load()
        return true
    }
}
