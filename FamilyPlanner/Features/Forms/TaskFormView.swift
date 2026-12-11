import SwiftUI

/// Form for a new or an existing task.
struct TaskFormView: View {
    @Environment(\.dismiss) private var dismiss

    let existing: TaskItem?
    /// The mail behind this task: the stored one, or the suggestion that is being accepted.
    private let source: MailSource?
    let members: [Member]
    let onSave: (TaskDraft) async -> Bool
    let onDelete: (String) async -> Bool
    /// Recurring tasks; nil where the data source does not offer them.
    let series: TaskSeriesActions?

    @State private var title: String
    @State private var assigneeId: String?
    @State private var hasDue: Bool
    @State private var due: Date
    @State private var hasTime: Bool
    @State private var dueTime: Date
    @State private var cash: String
    @State private var note: String
    @State private var alarmMinutes: Int?
    @State private var isSaving = false
    @State private var repeats = false
    @State private var rhythm = RhythmSettings()
    @State private var editingSeries: TaskSeriesDraft?

    init(
        existing: TaskItem?,
        members: [Member],
        prefill: TaskDraft? = nil,
        onSave: @escaping (TaskDraft) async -> Bool,
        onDelete: @escaping (String) async -> Bool,
        series: TaskSeriesActions? = nil
    ) {
        self.series = series
        self.existing = existing
        self.source = existing?.source ?? prefill?.source
        self.members = members
        self.onSave = onSave
        self.onDelete = onDelete
        // A suggestion from a mail fills the form of a new task; an existing task always wins.
        _title = State(initialValue: existing?.title ?? prefill?.title ?? "")
        _assigneeId = State(initialValue: existing?.assigneeId ?? prefill?.assigneeId)
        _note = State(initialValue: existing?.note ?? prefill?.note ?? "")
        _cash = State(initialValue: FormDates.text(fromCents: existing?.cashCents ?? prefill?.cashCents))
        let date = FormDates.date(fromISO: existing?.dueOn ?? prefill?.dueOn)
        _hasDue = State(initialValue: date != nil)
        _due = State(initialValue: date ?? Date())
        let time = (existing?.dueTime ?? prefill?.dueTime).flatMap { TimeOfDay(databaseValue: $0) }
        _hasTime = State(initialValue: time != nil && date != nil)
        _dueTime = State(initialValue: time.map { FormDates.date(from: $0) } ?? FormDates.date(from: .at(9, 0)))
        _alarmMinutes = State(initialValue: existing?.alarmMinutes)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Was ist zu tun?", text: $title)
                        .accessibilityIdentifier("task-title")
                    PersonPicker(title: "Wer", noneLabel: "Niemand", members: members, selection: $assigneeId)
                    TextField("Notiz (z. B. Formular mitbringen)", text: $note, axis: .vertical)
                        .lineLimit(1...4)
                        .accessibilityIdentifier("task-note")
                }
                if existing == nil && series != nil {
                    Section {
                        Toggle("Wiederholen", isOn: $repeats)
                            .accessibilityIdentifier("task-repeat")
                        if repeats {
                            RhythmFields(settings: $rhythm, startsOn: due)
                        }
                    }
                }
                Section {
                    if !repeats {
                        Toggle("Mit Datum", isOn: $hasDue)
                    }
                    if hasDue || repeats {
                        DatePicker(repeats ? "Ab" : "Bis", selection: $due, displayedComponents: .date)
                        Toggle("Mit Uhrzeit", isOn: $hasTime)
                        if hasTime {
                            DatePicker("Um", selection: $dueTime, displayedComponents: .hourAndMinute)
                                .accessibilityIdentifier("task-time")
                        }
                    }
                }
                if !repeats {
                    AlarmFields(
                        minutes: $alarmMinutes,
                        available: alarmAvailable,
                        unavailableHint: "Für einen Wecker brauchst du eine Person, ein Datum und eine Uhrzeit."
                    )
                }
                Section("Bargeld") {
                    TextField("Betrag in € (optional)", text: $cash)
                        .keyboardType(.decimalPad)
                        .accessibilityIdentifier("task-cash")
                }
                if let source {
                    MailSourceSection(source: source)
                }
                if let existing, let seriesId = existing.seriesId, let series {
                    seriesSection(seriesId: seriesId, actions: series)
                }
                if let existing {
                    Section {
                        DestructiveRow(
                            title: "Aufgabe löschen",
                            identifier: "task-delete",
                            confirmation: "Diese Aufgabe löschen?"
                        ) {
                            if await onDelete(existing.id) { dismiss() }
                        }
                    }
                }
            }
            .softFormStyle()
            .navigationTitle(existing == nil ? "Neue Aufgabe" : "Aufgabe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern", action: save)
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || isSaving
                            || (repeats && !seriesDraft.isValid))
                        .accessibilityIdentifier("task-save")
                }
            }
        }
    }

    /// A task that belongs to a series: change the rhythm of all of them, or end it.
    private func seriesSection(seriesId: String, actions: TaskSeriesActions) -> some View {
        Section("Wiederkehrend") {
            Button("Wiederholung bearbeiten") {
                Task { editingSeries = await actions.load(seriesId) }
            }
            .accessibilityIdentifier("task-edit-series")
            DestructiveRow(
                title: "Wiederholung beenden",
                identifier: "task-end-series",
                confirmation: "Diese Aufgabe kommt dann nicht mehr wieder. Offene künftige Aufgaben werden gelöscht."
            ) {
                if await actions.end(seriesId) { dismiss() }
            }
        }
        .sheet(item: $editingSeries) { editing in
            TaskSeriesFormView(series: editing, members: members) { changed in
                let saved = await actions.save(changed)
                if saved { dismiss() }
                return saved
            }
        }
    }

    /// The series that would be created if "Wiederholen" is on.
    private var seriesDraft: TaskSeriesDraft {
        var result = TaskSeriesDraft(
            id: nil,
            title: title,
            assigneeId: assigneeId,
            dueTime: hasTime ? FormDates.time(from: dueTime).description : nil,
            cashCents: FormDates.cents(from: cash),
            rhythm: rhythm.rhythm,
            weekdays: [],
            dayOfMonth: nil,
            startsOn: FormDates.iso(due),
            repeatUntil: nil
        )
        rhythm.fill(&result)
        return result
    }

    /// An alarm needs a person with a phone, a date and a time.
    private var alarmAvailable: Bool {
        AlarmFields.ringsFor(assigneeId) && hasDue && hasTime
    }

    private func save() {
        isSaving = true
        if repeats, let series {
            let created = seriesDraft
            Task {
                if await series.save(created) {
                    Haptics.saved()
                    dismiss()
                }
                isSaving = false
            }
            return
        }
        let draft = TaskDraft(
            id: existing?.id,
            title: title,
            assigneeId: assigneeId,
            dueOn: hasDue ? FormDates.iso(due) : nil,
            cashCents: FormDates.cents(from: cash),
            dueTime: hasDue && hasTime ? FormDates.time(from: dueTime).description : nil,
            alarmMinutes: alarmAvailable ? alarmMinutes : nil,
            source: existing == nil ? source : nil,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        Task {
            if await onSave(draft) {
                Haptics.saved()
                dismiss()
            }
            isSaving = false
        }
    }
}
