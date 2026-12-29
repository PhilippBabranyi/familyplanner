import Foundation

/// What the form of a task holds, without its look: what, until when, who, and the things that are rarely needed.
struct TaskForm {
    var title: String
    var note: String
    var cash: String
    var assigneeId: String?
    /// Until when, nil for a task without a date. The first day if it repeats.
    var due: Date?
    var hasTime: Bool
    var time: Date
    var alarmMinutes: Int?
    var repeats = false {
        didSet {
            guard repeats else { return }
            // It has to begin somewhere, and "every week" nearly always means the day that is already chosen.
            let start = due ?? today
            due = start
            if rhythm.weekdays.isEmpty {
                rhythm.weekdays = [WeekBuilder.weekday(of: start, calendar: WeekBuilder.calendar())]
            }
        }
    }
    var rhythm = RhythmSettings()
    let today: Date

    /// An existing task always wins; a suggestion from a mail fills the form of a new one.
    init(existing: TaskItem? = nil, prefill: TaskDraft? = nil, today: Date) {
        self.today = today
        title = existing?.title ?? prefill?.title ?? ""
        note = existing?.note ?? prefill?.note ?? ""
        cash = FormDates.text(fromCents: existing?.cashCents ?? prefill?.cashCents)
        assigneeId = existing?.assigneeId ?? prefill?.assigneeId
        due = FormDates.date(fromISO: existing?.dueOn ?? prefill?.dueOn)
        let clock = (existing?.dueTime ?? prefill?.dueTime).flatMap { TimeOfDay(databaseValue: $0) }
        hasTime = clock != nil && due != nil
        time = FormDates.date(from: clock ?? .at(9, 0))
        alarmMinutes = existing?.alarmMinutes
    }

    var canSave: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty && (!repeats || series.isValid)
    }

    // MARK: Until when

    /// Today and tomorrow are one tap away.
    var quickDays: [QuickDay] { ItemForm.quickDays(today: today) }

    func isOn(_ day: QuickDay) -> Bool { due.map(FormDates.iso) == FormDates.iso(day.date) }

    var isOnAnotherDay: Bool { due != nil && !quickDays.contains(where: isOn) }

    /// Another day than today or tomorrow: it begins with the one after that and can be changed then.
    mutating func chooseAnotherDay() {
        guard !isOnAnotherDay else { return }
        due = Calendar.current.date(byAdding: .day, value: 2, to: today)
    }

    // MARK: The alarm

    /// An alarm needs a person with a phone, a day and a time.
    var canRing: Bool { !repeats && AlarmFields.ringsFor(assigneeId) && due != nil && hasTime }

    // MARK: What is saved

    private var clock: String? { due != nil && hasTime ? FormDates.time(from: time).description : nil }

    func draft(id: String?, source: MailSource?) -> TaskDraft {
        TaskDraft(
            id: id, title: title, assigneeId: assigneeId, dueOn: due.map(FormDates.iso),
            cashCents: FormDates.cents(from: cash), dueTime: clock, alarmMinutes: canRing ? alarmMinutes : nil,
            source: id == nil ? source : nil, note: TaskDraft.cleanedNote(note)
        )
    }

    /// The series that is made if the task repeats.
    var series: TaskSeriesDraft {
        var result = TaskSeriesDraft(
            id: nil, title: title, assigneeId: assigneeId, dueTime: clock, cashCents: FormDates.cents(from: cash),
            rhythm: rhythm.rhythm, weekdays: [], dayOfMonth: nil, startsOn: FormDates.iso(due ?? today),
            repeatUntil: nil
        )
        rhythm.fill(&result)
        return result
    }
}
