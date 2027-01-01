import SwiftUI

/// Form for a new or an existing calendar item, one-off or as a series. It asks for what every appointment needs
/// (title, when, for whom); everything else is one line each below and says what is set.
struct CalendarItemFormView: View {
    @Environment(\.dismiss) private var dismiss

    let existing: StoredCalendarItem?
    /// The mail behind this item: the stored one, or the suggestion that is being accepted.
    private let source: MailSource?
    /// For "Heute" and "Morgen".
    let today: Date
    let members: [Member]
    let onSave: (CalendarItemDraft) async -> Bool
    let onDelete: (String) async -> Bool

    @State private var form: ItemForm
    @State private var isSaving = false
    @FocusState private var isNaming: Bool

    init(
        existing: StoredCalendarItem?,
        defaultDate: Date,
        today: Date,
        members: [Member],
        prefill: CalendarItemDraft? = nil,
        onSave: @escaping (CalendarItemDraft) async -> Bool,
        onDelete: @escaping (String) async -> Bool
    ) {
        self.existing = existing
        self.source = existing?.source ?? prefill?.source
        self.today = today
        self.members = members
        self.onSave = onSave
        self.onDelete = onDelete
        _form = State(initialValue: ItemForm(existing: existing, prefill: prefill, defaultDate: defaultDate))
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroll in
                fields
                    // What a switch brings appears below it, and that may be below the screen.
                    .onChange(of: form.isSeries) { _, isOn in if isOn { scroll.show(Self.weekdays) } }
                    .onChange(of: form.alarmMinutes != nil) { _, isOn in
                        if isOn { scroll.show(AlarmRows.minutesRow) }
                    }
            }
            .softFormStyle()
            .navigationTitle(existing == nil ? tr("Neuer Termin", "New appointment") : tr("Termin", "Appointment"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("Abbrechen", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Sichern", "Save"), action: save)
                        .disabled(!form.canSave || isSaving)
                        .accessibilityIdentifier("item-save")
                }
            }
            // A new appointment begins with its name.
            .onAppear { isNaming = form.title.isEmpty }
        }
    }

    private static let weekdays = "item-weekdays"

    private var fields: some View {
        Form {
            Section {
                FormTitleField(prompt: tr("Was steht an?", "What's on?"), text: $form.title, identifier: "item-title")
                    .focused($isNaming)
            }
            whenSection
            Section(tr("Für wen", "For whom")) {
                PersonChips(noneTitle: tr("Alle", "All"), members: members, selection: $form.assigneeId,
                            identifier: "item")
            }
            moreSection
            if let source {
                MailSourceSection(source: source)
            }
            if let existing {
                Section {
                    DestructiveRow(
                        title: existing.isSeries ? tr("Ganze Serie löschen", "Delete whole series")
                            : tr("Termin löschen", "Delete appointment"),
                        identifier: "item-delete",
                        confirmation: existing.isSeries ? tr("Die ganze Serie löschen?", "Delete the whole series?")
                            : nil
                    ) {
                        if await onDelete(existing.id) { dismiss() }
                    }
                }
            }
        }
    }

    private var whenSection: some View {
        Section(form.isSeries ? tr("Ab wann", "From when") : tr("Wann", "When")) {
            HStack(spacing: 8) {
                ForEach(ItemForm.quickDays(today: today)) { day in
                    ChoiceChip(title: day.title, isOn: form.isOn(day), identifier: "item-day-\(day.title)") {
                        form.date = day.date
                    }
                }
                Spacer(minLength: 0)
                DatePicker(tr("Tag", "Day"), selection: $form.date, displayedComponents: .date)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityIdentifier("item-date")
            }
            DatePicker(tr("Uhrzeit", "Time"), selection: $form.time, displayedComponents: .hourAndMinute)
                .accessibilityIdentifier("item-time")
        }
    }

    private var moreSection: some View {
        Section(tr("Mehr, nur wenn nötig", "More, only if needed")) {
            FormLine(title: tr("Ort", "Place"), systemImage: "mappin.and.ellipse", empty: tr("kein", "none"),
                     text: $form.place)
                .accessibilityIdentifier("item-place")
            FormLine(title: tr("Notiz", "Note"), systemImage: "text.alignleft", empty: tr("keine", "none"),
                     text: $form.note, wraps: true)
                .accessibilityIdentifier("item-note")
            FormLine(title: tr("Bargeld", "Cash"), systemImage: "eurosign", empty: tr("keins", "none"),
                     text: $form.cash, unit: "€")
                .keyboardType(.decimalPad)
                .accessibilityIdentifier("item-cash")
            Picker(selection: $form.remindMinutes) {
                ForEach(ReminderChoice.all, id: \.self) { Text(ReminderChoice.title($0)).tag($0) }
            } label: {
                FormLineLabel(title: tr("Erinnerung", "Reminder"), systemImage: "bell")
            }
            .accessibilityIdentifier("item-reminder")
            Toggle(isOn: $form.isSeries) {
                FormLineLabel(title: tr("Wiederholen", "Repeat"), systemImage: "repeat")
            }
            .accessibilityIdentifier("item-series")
            if form.isSeries { ItemSeriesRows(form: $form, id: Self.weekdays) }
            AlarmRows(
                minutes: $form.alarmMinutes, available: form.canRing,
                hint: form.canRing ? nil
                    : tr("Dafür oben eine Person mit Handy wählen", "Pick a person with a phone above first"),
                systemImage: "alarm"
            )
        }
    }

    private func save() {
        isSaving = true
        let draft = form.draft(id: existing?.id, source: source)
        Task {
            if await onSave(draft) {
                Haptics.saved()
                dismiss()
            }
            isSaving = false
        }
    }
}

/// How an appointment repeats: on which weekdays, until when, and not in the holidays.
private struct ItemSeriesRows: View {
    @Binding var form: ItemForm
    /// Names the line with the weekdays, to go to it.
    let id: String

    var body: some View {
        WeekdayChips(selection: $form.weekdays, identifier: "weekday")
            .id(id)
        Toggle(tr("Endet am", "Ends on"), isOn: $form.hasEnd)
        if form.hasEnd {
            DatePicker(tr("Letzter Tag", "Last day"), selection: $form.endDate, in: form.date...,
                       displayedComponents: .date)
        }
        Toggle(tr("Nicht in den Ferien", "Not during holidays"), isOn: $form.skipHolidays)
    }
}
