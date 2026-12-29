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
            .navigationTitle(existing == nil ? "Neue Aufgabe" : "Aufgabe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern", action: save)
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
                FormTitleField(prompt: "Was ist zu tun?", text: $form.title, identifier: "task-title")
                    .focused($isNaming)
            }
            whenSection
            Section("Wer macht das?") {
                PersonChips(
                    noneTitle: "Niemand", members: members, selection: $form.assigneeId, identifier: "task"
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
                    DestructiveRow(title: "Aufgabe löschen", identifier: "task-delete", confirmation: nil) {
                        if await onDelete(existing.id) { dismiss() }
                    }
                }
            }
        }
    }

    private var whenSection: some View {
        Section(form.repeats ? "Ab wann" : "Bis wann") {
            FlowLayout {
                if !form.repeats {
                    ChoiceChip(title: "Ohne Datum", isOn: form.due == nil, identifier: "task-day-none") {
                        form.due = nil
                    }
                }
                ForEach(form.quickDays) { day in
                    ChoiceChip(title: day.title, isOn: form.isOn(day), identifier: "task-day-\(day.title)") {
                        form.due = day.date
                    }
                }
                ChoiceChip(title: "Anderer Tag", isOn: form.isOnAnotherDay, identifier: "task-day-other") {
                    form.chooseAnotherDay()
                }
            }
            if let due = form.due, form.isOnAnotherDay {
                DatePicker(
                    "Tag", selection: Binding(get: { due }, set: { form.due = $0 }), displayedComponents: .date
                )
                .accessibilityIdentifier("task-date")
            }
        }
    }

    private var moreSection: some View {
        Section("Mehr, nur wenn nötig") {
            Toggle(isOn: Binding(get: { form.hasTime && form.due != nil }, set: { form.hasTime = $0 })) {
                FormLineLabel(
                    title: "Uhrzeit", systemImage: "clock", hint: form.due == nil ? "Dafür oben einen Tag wählen" : nil
                )
            }
            .disabled(form.due == nil)
            .accessibilityIdentifier("task-has-time")
            if form.hasTime, form.due != nil {
                DatePicker("Um", selection: $form.time, displayedComponents: .hourAndMinute)
                    .accessibilityIdentifier("task-time")
                    .id(Self.timeRow)
            }
            // A task that repeats has no note of its own.
            if !form.repeats {
                FormLine(title: "Notiz", systemImage: "text.alignleft", empty: "keine", text: $form.note, wraps: true)
                    .accessibilityIdentifier("task-note")
            }
            FormLine(title: "Bargeld", systemImage: "eurosign", empty: "keins", text: $form.cash, unit: "€")
                .keyboardType(.decimalPad)
                .accessibilityIdentifier("task-cash")
            if existing == nil && series != nil {
                Toggle(isOn: $form.repeats) { FormLineLabel(title: "Wiederholen", systemImage: "repeat") }
                    .accessibilityIdentifier("task-repeat")
                if form.repeats {
                    RhythmFields(settings: $form.rhythm, startsOn: form.due ?? form.today)
                }
            }
            if !form.repeats {
                AlarmRows(
                    minutes: $form.alarmMinutes, available: form.canRing,
                    hint: form.canRing ? nil : "Braucht eine Person mit Handy, einen Tag und eine Uhrzeit",
                    systemImage: "alarm"
                )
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
