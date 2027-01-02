import Foundation

/// Where the family's data comes from. Supabase in the app, in-memory data for UI tests.
protocol FamilyDataSource {
    // Tasks
    func loadTasks() async throws -> TaskBoard
    func setTaskStatus(id: String, status: TaskStatus) async throws
    func saveTask(_ draft: TaskDraft) async throws
    func deleteTask(id: String) async throws
    /// Moves every finished task out of the lists. Nothing is deleted.
    func archiveDoneTasks() async throws
    /// A recurring task. Saving creates or replaces its tasks of the coming 8 weeks (open ones only).
    func loadTaskSeries(id: String) async throws -> TaskSeriesDraft?
    func saveTaskSeries(_ draft: TaskSeriesDraft) async throws
    /// Removes the series and its future open tasks; finished and started ones stay as ordinary tasks.
    func deleteTaskSeries(id: String) async throws

    // Week, today, pickups, holidays
    /// One entry per child with a pickup (the items and holidays are the same in all of them). With no child set up
    /// there is a single entry without pickup data.
    func loadCalendar() async throws -> [CalendarData]
    func saveCalendarItem(_ draft: CalendarItemDraft) async throws
    func deleteCalendarItem(id: String) async throws
    // The pickup functions take the child (`PickupChild.id`); nil means the first child.
    /// Replaces all pickup times of a child: weekdays that are missing have no pickup.
    func setPickupTimes(_ times: [Weekday: TimeOfDay], child: String?) async throws
    /// Who picks up on a day (`yyyy-MM-dd`); nil removes the entry, so that nobody is entered.
    func setPickupDriver(day: String, memberId: String?, child: String?) async throws
    /// Changes the pickup on a single day (`yyyy-MM-dd`); nil goes back to the weekly pickup time.
    func setPickupOverride(day: String, override: PickupOverride?, child: String?) async throws
    /// Stores rhythm rows of the "take along" notes (one per weekday and start day).
    func setPickupNotes(_ notes: [PickupNote], child: String?) async throws
    /// Sets the note of a single day (`yyyy-MM-dd`); nil goes back to the rhythm.
    func setPickupNoteOverride(day: String, note: String?, child: String?) async throws
    /// Minutes before the pickup at which the reminder comes.
    func setPickupReminder(minutes: Int, child: String?) async throws
    /// Minutes before the pickup at which the person who picks up gets an alarm; nil switches it off.
    func setPickupAlarm(minutes: Int?, child: String?) async throws
    // The drop-off ("Wegbringen") works like the pickup; see DropoffDataSource.swift.
    func setDropoffTimes(_ times: [Weekday: TimeOfDay], remindMinutes: Int, child: String?) async throws
    func setDropoffDriver(day: String, memberId: String?, child: String?) async throws
    func setDropoffOverride(day: String, override: PickupOverride?, child: String?) async throws
    func setDropoffDefaultDriver(memberId: String?, child: String?) async throws
    /// The member id of the signed-in person, to find the alarms that are for this phone.
    func currentMemberId() async throws -> String?
    func addHoliday(name: String, startsOn: String, endsOn: String) async throws
    func deleteHoliday(id: String) async throws

    // Mail suggestions and push
    /// Open suggestions (status "new") that have something to do, newest first.
    func loadSuggestions() async throws -> [InboxSuggestion]
    func decideSuggestion(id: String, decision: SuggestionDecision) async throws
    /// Lets the AI read a pasted text (for example a WhatsApp message) and saves what it finds as suggestions.
    func submitText(_ text: String) async throws -> TextIntakeResult
    /// A photo of a document (invitation, letter, invoice) as a JPEG; the AI makes suggestions out of it.
    func submitPhoto(_ jpeg: Data) async throws -> TextIntakeResult
    /// A photo of a recipe as a JPEG; the AI reads its ingredients. Nil if the photo shows no recipe.
    func readRecipe(_ jpeg: Data) async throws -> Recipe?
    func sortList(kind: String, items: [ListSortItem]) async throws -> ListSortProposal?
    /// Registers this phone for push notifications.
    /// `language` is "de" or "en": the language of the pushes for this phone.
    func registerDevice(token: String, language: String) async throws
    /// When the daily digest last ran; nil if it never did or the table does not exist yet.
    func loadDigestStatus() async throws -> DigestStatus?
    /// What this person switched off of the push kinds; everything is on until they change it.
    func loadPushPreferences() async throws -> PushPreferences
    func setPushPreference(kind: PushKind, enabled: Bool) async throws
    /// When the newest mail suggestion came in, nil if there is none.
    func loadLastMailAt() async throws -> Date?
    /// Marks the cash of an entry on a day as at hand (or takes the mark away).
    func setCashReady(sourceId: String, day: String, ready: Bool) async throws
    /// Marks an appointment on one day as cancelled (or takes the mark away). Other days of a series stay.
    func setCancelled(itemId: String, day: String, cancelled: Bool) async throws

    // Absences (holiday trips)
    func saveAbsence(_ draft: AbsenceDraft) async throws
    func deleteAbsence(id: String) async throws

    // Free-form lists (packing list, ...)
    func loadLists() async throws -> [CustomList]
    func createList(name: String, kind: CustomListKind) async throws -> CustomList
    /// Deletes the list with all its items.
    func deleteList(id: String) async throws
    func renameList(id: String, name: String) async throws
    func setListArchived(id: String, archived: Bool) async throws
    func loadListItems(listId: String) async throws -> [CustomListItem]
    /// How many items are open, by list id. Lists without open items are missing.
    func loadOpenListItemCounts() async throws -> [String: Int]
    func addListItem(listId: String, draft: CustomListItemDraft) async throws -> CustomListItem
    func updateListItem(id: String, draft: CustomListItemDraft) async throws
    func setListItemDone(id: String, done: Bool) async throws
    func deleteListItem(id: String) async throws
    /// Saves the order of the items and the heading of each: the first comes first.
    func placeListItems(_ placements: [ListItemPlacement]) async throws

    // People
    func loadMembers() async throws -> [Member]
    /// Display name of the signed-in person, if known.
    func currentMemberName() async throws -> String?
    /// The named places of the family ("Zuhause", "Schule"); none if they cannot be loaded.
    func loadPlaces() async -> [FamilyPlace]
    /// The occasions that come back every year (birthdays, ...); none if they cannot be loaded.
    func loadOccasions() async -> [Occasion]
    func saveOccasion(_ draft: OccasionDraft) async throws
    func deleteOccasion(id: String) async throws
    /// How many days before this person wants the reminder for occasions; nil = as the occasion says.
    func loadOccasionDays() async -> Int?
    func setOccasionDays(_ days: Int?) async throws
}

extension FamilyDataSource {
    // Sources without notes (tests) ignore them.
    func setPickupNotes(_ notes: [PickupNote], child: String?) async throws {}
    func setPickupNoteOverride(day: String, note: String?, child: String?) async throws {}
    func loadDigestStatus() async throws -> DigestStatus? { nil }
    /// Sources without places (tests) have none, so no weather is shown.
    func loadPlaces() async -> [FamilyPlace] { [] }
    /// Sources without occasions (tests) have none.
    func loadOccasions() async -> [Occasion] { [] }
    func saveOccasion(_ draft: OccasionDraft) async throws { throw DataSourceError.unsupported }
    func deleteOccasion(id: String) async throws { throw DataSourceError.unsupported }
    func loadOccasionDays() async -> Int? { nil }
    func setOccasionDays(_ days: Int?) async throws { throw DataSourceError.unsupported }
    func loadPushPreferences() async throws -> PushPreferences { PushPreferences() }
    func setPushPreference(kind: PushKind, enabled: Bool) async throws { throw DataSourceError.unsupported }
    func loadLastMailAt() async throws -> Date? { nil }
    func submitText(_ text: String) async throws -> TextIntakeResult { throw DataSourceError.unsupported }
    func submitPhoto(_ jpeg: Data) async throws -> TextIntakeResult { throw DataSourceError.unsupported }
    func readRecipe(_ jpeg: Data) async throws -> Recipe? { throw DataSourceError.unsupported }
    func setCashReady(sourceId: String, day: String, ready: Bool) async throws {}
    func setCancelled(itemId: String, day: String, cancelled: Bool) async throws {}
    func setPickupAlarm(minutes: Int?, child: String?) async throws {}
    func currentMemberId() async throws -> String? { nil }
    func loadTaskSeries(id: String) async throws -> TaskSeriesDraft? { nil }
    func saveTaskSeries(_ draft: TaskSeriesDraft) async throws {}
    func deleteTaskSeries(id: String) async throws {}
    func archiveDoneTasks() async throws {}
    func saveAbsence(_ draft: AbsenceDraft) async throws { throw DataSourceError.unsupported }
    func deleteAbsence(id: String) async throws { throw DataSourceError.unsupported }
    // Sources without lists (tests) have none.
    func loadLists() async throws -> [CustomList] { [] }
    func createList(name: String, kind: CustomListKind) async throws -> CustomList {
        throw DataSourceError.unsupported
    }
    func createList(name: String) async throws -> CustomList { try await createList(name: name, kind: .general) }
    func deleteList(id: String) async throws { throw DataSourceError.unsupported }
    func renameList(id: String, name: String) async throws { throw DataSourceError.unsupported }
    func setListArchived(id: String, archived: Bool) async throws { throw DataSourceError.unsupported }
    func loadListItems(listId: String) async throws -> [CustomListItem] { [] }
    /// Counts list by list. The database has a faster way.
    func loadOpenListItemCounts() async throws -> [String: Int] {
        var counts: [String: Int] = [:]
        for list in try await loadLists() {
            let open = try await loadListItems(listId: list.id).filter { !$0.isDone }.count
            if open > 0 { counts[list.id] = open }
        }
        return counts
    }
    func addListItem(listId: String, draft: CustomListItemDraft) async throws -> CustomListItem {
        throw DataSourceError.unsupported
    }
    func updateListItem(id: String, draft: CustomListItemDraft) async throws { throw DataSourceError.unsupported }
    func setListItemDone(id: String, done: Bool) async throws { throw DataSourceError.unsupported }
    func deleteListItem(id: String) async throws { throw DataSourceError.unsupported }
    func placeListItems(_ placements: [ListItemPlacement]) async throws { throw DataSourceError.unsupported }
}

/// In-memory source with invented data. Used for UI tests and previews.
/// A push address and the language the phone wants its pushes in.
struct RegisteredDevice: Equatable {
    let token: String
    let language: String
}

actor DemoDataSource: FamilyDataSource {
    private var board = DemoData.launchBoard
    var calendar = DemoData.launchCalendar
    private var suggestions = DemoData.suggestions
    private var taskSeries: [String: TaskSeriesDraft] = [:]
    private var pushPreferences = PushPreferences()
    private var digestStatus: DigestStatus?
    private var pushSavingFails = false
    private var places = [FamilyPlace(name: "Zuhause", search: "Musterstadt")]
    // The occasions; their methods are in DemoOccasions.swift.
    var occasions: [Occasion] = DemoOccasions.launch
    var occasionDays: Int?
    // The free-form lists; their methods are in DemoLists.swift.
    var customLists: [CustomList] = DemoData.launchLists.lists
    var customItems: [String: [CustomListItem]] = DemoData.launchLists.items
    /// What a photo of a recipe gives: a small invented recipe, or nothing. `recipeFails`: the server is down.
    var recipeToRead: Recipe? = .demo
    var recipeFails = false, reorderFails = false, archiveFails = false, addFails = false
    /// The next new entry of a list takes this long to be saved, only that one.
    var slowAdd: Duration?
    /// What sorting a list gives, set by tests; nil: the demo sorts by heading and name and merges equal names.
    var sortAnswer: Result<ListSortProposal?, Error>?
    /// How often the calendar was asked for, and an optional pause per request: lets the tests check loading.
    private(set) var calendarLoads = 0
    /// The texts that were sent to be read, and what the pretend server answers (for the tests).
    private(set) var submittedTexts: [String] = []
    /// For the tests: the push addresses handed over, with the language.
    private(set) var registeredDevices: [RegisteredDevice] = []
    private(set) var submittedPhotos: [Data] = []
    private var textOutcome = TextOutcome.saved

    enum TextOutcome { case saved, nothingToDo, fails }

    func setTextOutcome(_ outcome: TextOutcome) { textOutcome = outcome }
    private let calendarDelay: Duration?
    /// A pause after a read of the shopping list or of list items has taken its snapshot: it behaves like a slow
    /// network answer that was asked for before a later change (for the tests).
    private let readDelay: Duration?

    init(calendarDelay: Duration? = nil, readDelay: Duration? = nil) {
        self.calendarDelay = calendarDelay
        self.readDelay = readDelay
    }

    func loadTasks() async throws -> TaskBoard { board }

    func setTaskStatus(id: String, status: TaskStatus) async throws {
        guard let index = board.tasks.firstIndex(where: { $0.id == id }) else { return }
        board.tasks[index].status = status
    }

    func saveTask(_ draft: TaskDraft) async throws {
        let name = DemoData.members.first { $0.id == draft.assigneeId }?.name
        let due = DueText.make(from: draft.dueOn)
        if let id = draft.id, let index = board.tasks.firstIndex(where: { $0.id == id }) {
            board.tasks[index].title = draft.title
            board.tasks[index].assignee = name
            board.tasks[index].assigneeId = draft.assigneeId
            board.tasks[index].dueOn = draft.dueOn
            board.tasks[index].dueTime = draft.dueOn == nil ? nil : draft.dueTime
            board.tasks[index].alarmMinutes = draft.alarmMinutes
            board.tasks[index].due = due
            board.tasks[index].cashCents = draft.cashCents
            board.tasks[index].note = draft.note
        } else {
            board.tasks.append(TaskItem(
                id: UUID().uuidString, title: draft.title, assignee: name, assigneeId: draft.assigneeId,
                dueOn: draft.dueOn, dueTime: draft.dueOn == nil ? nil : draft.dueTime, due: due, status: .open,
                cashCents: draft.cashCents, source: draft.source, alarmMinutes: draft.alarmMinutes,
                note: draft.note
            ))
        }
    }

    func deleteTask(id: String) async throws {
        board.tasks.removeAll { $0.id == id }
    }

    func archiveDoneTasks() async throws {
        board.archiveDone()
    }

    func loadTaskSeries(id: String) async throws -> TaskSeriesDraft? { taskSeries[id] }

    /// Keeps the series only; the demo does not create the tasks of the coming weeks.
    func saveTaskSeries(_ draft: TaskSeriesDraft) async throws {
        var stored = draft
        let id = draft.id ?? UUID().uuidString
        stored.id = id
        taskSeries[id] = stored
    }

    func deleteTaskSeries(id: String) async throws {
        taskSeries[id] = nil
    }

    func pauseForSlowRead() async throws {
        if let readDelay { try await Task.sleep(for: readDelay) }
    }

    func loadCalendar() async throws -> [CalendarData] {
        calendarLoads += 1
        if let calendarDelay { try await Task.sleep(for: calendarDelay) }
        var answer = calendar
        answer.datedTasks = board.tasks.filter { $0.dueOn != nil }
        return [answer]
    }

    func saveCalendarItem(_ draft: CalendarItemDraft) async throws {
        let name = DemoData.members.first { $0.id == draft.assigneeId }?.name
        let item = StoredCalendarItem(
            id: draft.id ?? UUID().uuidString, title: draft.title,
            note: draft.note.isEmpty ? nil : draft.note,
            place: CalendarItemDraft.cleanedPlace(draft.place).nilIfEmpty,
            startsOn: draft.startsOn, time: draft.time,
            weekdays: draft.weekdays, repeatUntil: draft.repeatUntil, skipHolidays: draft.skipHolidays,
            assigneeId: draft.assigneeId, assignee: name, cashCents: draft.cashCents,
            alarmMinutes: draft.alarmMinutes,
            source: draft.source ?? calendar.items.first { $0.id == draft.id }?.source,
            remindMinutes: ReminderChoice.clean(draft.remindMinutes)
        )
        if let index = calendar.items.firstIndex(where: { $0.id == item.id }) {
            calendar.items[index] = item
        } else {
            calendar.items.append(item)
        }
    }

    func deleteCalendarItem(id: String) async throws {
        calendar.items.removeAll { $0.id == id }
    }

    func setPickupTimes(_ times: [Weekday: TimeOfDay], child: String?) async throws {
        calendar.pickups = times
    }

    func setPickupDriver(day: String, memberId: String?, child: String?) async throws {
        calendar.pickupDrivers[day] = memberId
    }

    func setPickupOverride(day: String, override: PickupOverride?, child: String?) async throws {
        calendar.pickupOverrides[day] = override
    }

    func setPickupNotes(_ notes: [PickupNote], child: String?) async throws {
        for note in notes {
            calendar.pickupNotes.removeAll { $0.weekday == note.weekday && $0.validFrom == note.validFrom }
            calendar.pickupNotes.append(note)
        }
    }

    func setPickupNoteOverride(day: String, note: String?, child: String?) async throws {
        calendar.pickupNoteOverrides[day] = note
    }

    func setPickupReminder(minutes: Int, child: String?) async throws {
        calendar.remindMinutes = minutes
    }

    func setPickupAlarm(minutes: Int?, child: String?) async throws {
        calendar.pickupAlarmMinutes = minutes
    }

    func currentMemberId() async throws -> String? { "Alex" }

    func addHoliday(name: String, startsOn: String, endsOn: String) async throws {
        calendar.holidays.append(Holiday(id: UUID().uuidString, name: name, startsOn: startsOn, endsOn: endsOn))
    }

    func deleteHoliday(id: String) async throws {
        calendar.holidays.removeAll { $0.id == id }
    }

    func loadSuggestions() async throws -> [InboxSuggestion] { suggestions }

    func decideSuggestion(id: String, decision: SuggestionDecision) async throws {
        suggestions.removeAll { $0.id == id }
    }

    func submitText(_ text: String) async throws -> TextIntakeResult {
        submittedTexts.append(text)
        switch textOutcome {
        case .fails: throw DataSourceError.unsupported
        case .nothingToDo: return .nothingToDo
        case .saved:
            let line = text.split(separator: "\n").first.map(String.init) ?? text
            suggestions.append(InboxSuggestion(
                id: UUID().uuidString, kind: .task, title: line, summary: "", sender: InboxSuggestion.pastedTextSender,
                subject: line
            ))
            return .saved(1)
        }
    }

    func submitPhoto(_ jpeg: Data) async throws -> TextIntakeResult {
        submittedPhotos.append(jpeg)
        switch textOutcome {
        case .fails: throw DataSourceError.unsupported
        case .nothingToDo: return .nothingToDo
        case .saved:
            suggestions.append(InboxSuggestion(
                id: UUID().uuidString, kind: .event, title: "Geburtstag", summary: "", sender: "Foto", subject: "Foto"
            ))
            return .saved(1)
        }
    }

    func registerDevice(token: String, language: String) async throws {
        registeredDevices.append(RegisteredDevice(token: token, language: language))
    }
    func loadDigestStatus() async throws -> DigestStatus? { digestStatus }
    /// For the tests: what the server says about its last runs.
    func setDigestStatus(_ status: DigestStatus?) { digestStatus = status }
    func loadPushPreferences() async throws -> PushPreferences { pushPreferences }
    func setPushPreference(kind: PushKind, enabled: Bool) async throws {
        if pushSavingFails { throw URLError(.notConnectedToInternet) }
        pushPreferences = pushPreferences.setting(kind, to: enabled)
    }
    /// For the tests: from now on saving a push setting fails, like without network.
    func makePushSavingFail() { pushSavingFails = true }

    func loadMembers() async throws -> [Member] { DemoData.members }
    func loadPlaces() async -> [FamilyPlace] { places }
    /// Replaces the places of the demo (tests).
    func setPlaces(_ new: [FamilyPlace]) { places = new }

    func currentMemberName() async throws -> String? { "Alex" }
}
