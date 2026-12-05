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
            board = loaded
            errorMessage = nil
        } catch {
            // A request that was cancelled (the view went away, a newer load started) is not an error.
            if isCancellation(error) { return }
            errorMessage = "Aufgaben konnten nicht geladen werden."
        }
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
            errorMessage = "Die Änderung konnte nicht gespeichert werden."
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
            errorMessage = "Das Archivieren hat nicht geklappt."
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
        return await perform("Die Aufgabe konnte nicht gespeichert werden.") { try await $0.saveTask(clean) }
    }

    /// Finishes the task (used when it is ticked off on the watch).
    func markDone(id: String) async -> Bool {
        await perform("Die Änderung konnte nicht gespeichert werden.") {
            try await $0.setTaskStatus(id: id, status: .done)
        }
    }

    func delete(id: String) async -> Bool {
        let removed = board.tasks.first { $0.id == id }
        let deleted = await perform("Die Aufgabe konnte nicht gelöscht werden.") { try await $0.deleteTask(id: id) }
        if deleted, let removed { offerUndo(of: removed) }
        return deleted
    }
}

@MainActor
final class ShoppingViewModel: ObservableObject {
    @Published private(set) var list = ShoppingList(items: [])
    @Published private(set) var errorMessage: String?

    private let source: FamilyDataSource

    init(source: FamilyDataSource) {
        self.source = source
    }

    func load() async {
        do {
            list = try await source.loadShoppingList()
            errorMessage = nil
        } catch {
            // A request that was cancelled (the view went away, a newer load started) is not an error.
            if isCancellation(error) { return }
            errorMessage = "Einkaufsliste konnte nicht geladen werden."
        }
    }

    func toggle(_ id: String) async {
        guard let item = list.items.first(where: { $0.id == id }) else { return }
        let previous = list
        list.toggle(id)
        do {
            try await source.setInBasket(id: id, inBasket: !item.isInBasket)
            errorMessage = nil
        } catch {
            list = previous
            errorMessage = "Die Änderung konnte nicht gespeichert werden."
        }
    }

    func add(name: String) async {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            let item = try await source.addShoppingItem(name: trimmed)
            list.items.append(item)
            errorMessage = nil
        } catch {
            errorMessage = "Der Artikel konnte nicht hinzugefügt werden."
        }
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
    /// The day the app treats as today. It moves on by itself (see `rollOver`) when the app stays open overnight.
    @Published private(set) var today: Date
    /// Tells the current time when "today" has to move on. Nil (previews, tests): today stays as given at the start.
    private let clock: (() -> Date)?
    let source: FamilyDataSource
    let calendar = WeekBuilder.calendar()
    private var running: Task<Void, Never>?
    /// How many changes were made so far, and how many when the running load started.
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

    /// Moves "today" on if the calendar day changed since the app last looked, for example because it was left open
    /// overnight. A person who looked at the current week keeps looking at the current week.
    func rollOver() {
        guard let now = clock?(), !calendar.isDate(now, inSameDayAs: today) else { return }
        let followsCurrentWeek = shownWeekStart == weekStart
        today = now
        weekStart = WeekBuilder.weekStart(containing: now, calendar: calendar)
        if followsCurrentWeek { shownWeekStart = weekStart }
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

    func members() async -> [Member] {
        (try? await source.loadMembers()) ?? []
    }

    func storedItem(id: String) -> StoredCalendarItem? {
        data.items.first { $0.id == id }
    }

    /// Loads the week. If a load is already running (the app asks from two places when it opens), this one joins
    /// it instead of asking the server again. After a change, a new load always starts: it must not show old data.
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

    private func performLoad() async {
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
            calendars = loaded.isEmpty ? [CalendarData()] : loaded
            lastLoadedAt = Date()
            errorMessage = nil
            await afterLoad?(calendars, await memberIdRequest ?? nil, Date())
        } catch {
            // A request that was cancelled (the view went away, a newer load started) is not an error.
            if isCancellation(error) { return }
            errorMessage = "Der Wochenplan konnte nicht geladen werden."
        }
    }

    func save(_ draft: CalendarItemDraft) async -> Bool {
        let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return false }
        var clean = draft
        clean.title = title
        return await change("Der Termin konnte nicht gespeichert werden.") { try await $0.saveCalendarItem(clean) }
    }

    func deleteItem(id: String) async -> Bool {
        let removed = storedItem(id: id)
        let deleted = await change("Der Termin konnte nicht gelöscht werden.") {
            try await $0.deleteCalendarItem(id: id)
        }
        if deleted, let removed { offerUndo(of: removed) }
        return deleted
    }

    /// True if the item of today has already begun.
    func hasStarted(_ item: WeekItem, at now: Date = Date()) -> Bool {
        let parts = calendar.dateComponents([.hour, .minute], from: now)
        return item.time < TimeOfDay.at(parts.hour ?? 0, parts.minute ?? 0)
    }

    func addHoliday(name: String, startsOn: String, endsOn: String) async -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, startsOn <= endsOn else { return false }
        return await change("Die Ferien konnten nicht gespeichert werden.") {
            try await $0.addHoliday(name: trimmed, startsOn: startsOn, endsOn: endsOn)
        }
    }

    func deleteHoliday(id: String) async -> Bool {
        await change("Die Ferien konnten nicht gelöscht werden.") { try await $0.deleteHoliday(id: id) }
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
            errorMessage = failure
            errorDetail = Self.detail(of: error)
            return false
        }
        errorDetail = nil
        changes += 1
        await load()
        return true
    }
}
