import SwiftUI

/// Form for a new or an existing task. Like the one of an appointment it asks for what every task needs (what, until
/// when, who); everything else is one line each below and says what is set.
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

    @State private var form: TaskForm
    @State private var isSaving = false
    @State private var editingSeries: TaskSeriesDraft?
    @FocusState private var isNaming: Bool

    init(
        existing: TaskItem?,
        today: Date,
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
        _form = State(initialValue: TaskForm(existing: existing, prefill: prefill, today: today))
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroll in
                fields
                    .onChange(of: form.repeats) { _, isOn in if isOn { scroll.show(RhythmFields.firstRow) } }
                    .onChange(of: form.hasTime) { _, isOn in if isOn { scroll.show(Self.timeRow) } }
                    .onChange(of: form.alarmMinutes != nil) { _, isOn in
                        if isOn { scroll.show(AlarmRows.minutesRow) }
                    }
            }
            .softFormStyle()
            .navigationTitle(existing == nil ? tr("Neue Aufgabe", "New task") : tr("Aufgabe", "Task"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("Abbrechen", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Sichern", "Save"), action: save)
                        .disabled(!form.canSave || isSaving)
                        .accessibilityIdentifier("task-save")
                }
            }
            // A new task begins with its name.
            .onAppear { isNaming = form.title.isEmpty }
        }
    }

    private static let timeRow = "task-time-row"

    private var fields: some View {
        Form {
            Section {
                FormTitleField(prompt: tr("Was ist zu tun?", "What needs doing?"),
                               text: $form.title, identifier: "task-title")
                    .focused($isNaming)
            }
            whenSection
            Section(tr("Wer macht das?", "Who will do it?")) {
                PersonChips(
                    noneTitle: tr("Niemand", "Nobody"), members: members, selection: $form.assigneeId,
                    identifier: "task"
                )
            }
            moreSection
            if let source {
                MailSourceSection(source: source)
            }
            if let existing, let seriesId = existing.seriesId, let series {
                seriesSection(seriesId: seriesId, actions: series)
            }
            if let existing {
                Section {
                    DestructiveRow(title: tr("Aufgabe löschen", "Delete task"), identifier: "task-delete",
                                   confirmation: nil) {
                        if await onDelete(existing.id) { dismiss() }
                    }
                }
            }
        }
    }

    private var whenSection: some View {
        Section(form.repeats ? tr("Ab wann", "From when") : tr("Bis wann", "By when")) {
            FlowLayout {
                if !form.repeats {
                    ChoiceChip(title: tr("Ohne Datum", "No date"), isOn: form.due == nil,
                               identifier: "task-day-none") {
                        form.due = nil
                    }
                }
                ForEach(form.quickDays) { day in
                    ChoiceChip(title: day.title, isOn: form.isOn(day), identifier: "task-day-\(day.title)") {
                        form.due = day.date
                    }
                }
                ChoiceChip(title: tr("Anderer Tag", "Another day"), isOn: form.isOnAnotherDay,
                           identifier: "task-day-other") {
                    form.chooseAnotherDay()
                }
            }
            if let due = form.due, form.isOnAnotherDay {
                DatePicker(
                    tr("Tag", "Day"), selection: Binding(get: { due }, set: { form.due = $0 }),
                    displayedComponents: .date
                )
                .accessibilityIdentifier("task-date")
            }
        }
    }

    private var moreSection: some View {
        Section(tr("Mehr, nur wenn nötig", "More, only if needed")) {
            Toggle(isOn: Binding(get: { form.hasTime && form.due != nil }, set: { form.hasTime = $0 })) {
                FormLineLabel(
                    title: tr("Uhrzeit", "Time"), systemImage: "clock",
                    hint: form.due == nil ? tr("Dafür oben einen Tag wählen", "Pick a day above first") : nil
                )
            }
            .disabled(form.due == nil)
            .accessibilityIdentifier("task-has-time")
            if form.hasTime, form.due != nil {
                DatePicker(tr("Um", "At"), selection: $form.time, displayedComponents: .hourAndMinute)
                    .accessibilityIdentifier("task-time")
                    .id(Self.timeRow)
            }
            // A task that repeats has no note of its own.
            if !form.repeats {
                FormLine(title: tr("Notiz", "Note"), systemImage: "text.alignleft", empty: tr("keine", "none"),
                         text: $form.note, wraps: true)
                    .accessibilityIdentifier("task-note")
            }
            FormLine(title: tr("Bargeld", "Cash"), systemImage: "eurosign", empty: tr("keins", "none"),
                     text: $form.cash, unit: "€")
                .keyboardType(.decimalPad)
                .accessibilityIdentifier("task-cash")
            if existing == nil && series != nil {
                Toggle(isOn: $form.repeats) {
                    FormLineLabel(title: tr("Wiederholen", "Repeat"), systemImage: "repeat")
                }
                .accessibilityIdentifier("task-repeat")
                if form.repeats {
                    RhythmFields(settings: $form.rhythm, startsOn: form.due ?? form.today)
                }
            }
            if !form.repeats {
                AlarmRows(
                    minutes: $form.alarmMinutes, available: form.canRing,
                    hint: form.canRing ? nil
                        : tr("Braucht eine Person mit Handy, einen Tag und eine Uhrzeit",
                             "Needs a person with a phone, a day and a time"),
                    systemImage: "alarm"
                )
            }
        }
    }

    /// A task that belongs to a series: change the rhythm of all of them, or end it.
    private func seriesSection(seriesId: String, actions: TaskSeriesActions) -> some View {
        Section(tr("Wiederkehrend", "Recurring")) {
            Button(tr("Wiederholung bearbeiten", "Edit repetition")) {
                Task { editingSeries = await actions.load(seriesId) }
            }
            .accessibilityIdentifier("task-edit-series")
            DestructiveRow(
                title: tr("Wiederholung beenden", "End repetition"),
                identifier: "task-end-series",
                confirmation: tr("Diese Aufgabe kommt dann nicht mehr wieder. "
                                    + "Offene künftige Aufgaben werden gelöscht.",
                                 "This task then stops recurring. Open future tasks are deleted.")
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

    private func save() {
        isSaving = true
        let form = self.form
        Task {
            let saved: Bool
            if form.repeats, let series {
                saved = await series.save(form.series)
            } else {
                saved = await onSave(form.draft(id: existing?.id, source: source))
            }
            if saved {
                Haptics.saved()
                dismiss()
            }
            isSaving = false
        }
    }
}
