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
                    .onChange(of: form.isSeries) { _, isOn in if isOn { show(Self.weekdays, scroll) } }
                    .onChange(of: form.alarmMinutes != nil) { _, isOn in
                        if isOn { show(AlarmRows.minutesRow, scroll) }
                    }
            }
            .softFormStyle()
            // The people are still above the keyboard while the name is typed.
            .listSectionSpacing(.compact)
            .navigationTitle(existing == nil ? "Neuer Termin" : "Termin")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern", action: save)
                        .disabled(!form.canSave || isSaving)
                        .accessibilityIdentifier("item-save")
                }
            }
            // A new appointment begins with its name.
            .onAppear { isNaming = form.title.isEmpty }
        }
    }

    private static let weekdays = "item-weekdays"

    private func show(_ row: String, _ scroll: ScrollViewProxy) {
        Task {
            // The line has to be there before one can go to it.
            try? await Task.sleep(for: .milliseconds(100))
            withAnimation { scroll.scrollTo(row, anchor: .center) }
        }
    }

    private var fields: some View {
        Form {
            Section {
                TextField("Was steht an?", text: $form.title)
                    .font(.system(size: 18, weight: .semibold))
                    .focused($isNaming)
                    .submitLabel(.done)
                    .accessibilityIdentifier("item-title")
            }
            whenSection
            whoSection
            moreSection
            if let source {
                MailSourceSection(source: source)
            }
            if let existing {
                Section {
                    DestructiveRow(
                        title: existing.isSeries ? "Ganze Serie löschen" : "Termin löschen",
                        identifier: "item-delete",
                        confirmation: existing.isSeries ? "Die ganze Serie löschen?" : "Diesen Termin löschen?"
                    ) {
                        if await onDelete(existing.id) { dismiss() }
                    }
                }
            }
        }
    }

    private var whenSection: some View {
        Section(form.isSeries ? "Ab wann" : "Wann") {
            HStack(spacing: 8) {
                ForEach(ItemForm.quickDays(today: today)) { day in
                    ChoiceChip(title: day.title, isOn: form.isOn(day), identifier: "item-day-\(day.title)") {
                        form.date = day.date
                    }
                }
                Spacer(minLength: 0)
                DatePicker("Tag", selection: $form.date, displayedComponents: .date)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityIdentifier("item-date")
            }
            DatePicker("Uhrzeit", selection: $form.time, displayedComponents: .hourAndMinute)
                .accessibilityIdentifier("item-time")
        }
    }

    private var whoSection: some View {
        Section("Für wen") {
            FlowLayout {
                ChoiceChip(title: "Alle", isOn: form.assigneeId == nil, identifier: "item-for-all") {
                    form.assigneeId = nil
                }
                ForEach(members) { member in
                    ChoiceChip(
                        title: member.name, isPerson: true, isOn: form.assigneeId == member.id,
                        identifier: "item-for-\(member.name)"
                    ) { form.assigneeId = member.id }
                }
            }
        }
    }

    private var moreSection: some View {
        Section("Mehr, nur wenn nötig") {
            FormLine(title: "Ort", systemImage: "mappin.and.ellipse", empty: "kein", text: $form.place)
                .accessibilityIdentifier("item-place")
            FormLine(title: "Notiz", systemImage: "text.alignleft", empty: "keine", text: $form.note, wraps: true)
                .accessibilityIdentifier("item-note")
            FormLine(title: "Bargeld", systemImage: "eurosign", empty: "keins", text: $form.cash, unit: "€")
                .keyboardType(.decimalPad)
                .accessibilityIdentifier("item-cash")
            Picker(selection: $form.remindMinutes) {
                ForEach(ReminderChoice.all, id: \.self) { Text(ReminderChoice.title($0)).tag($0) }
            } label: {
                FormLineLabel(title: "Erinnerung", systemImage: "bell")
            }
            .accessibilityIdentifier("item-reminder")
            Toggle(isOn: $form.isSeries) {
                FormLineLabel(title: "Wiederholen", systemImage: "repeat")
            }
            .accessibilityIdentifier("item-series")
            if form.isSeries { ItemSeriesRows(form: $form, id: Self.weekdays) }
            AlarmRows(
                minutes: $form.alarmMinutes, available: form.canRing,
                hint: form.canRing ? nil : "Dafür oben eine Person mit Handy wählen", systemImage: "alarm"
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
        HStack(spacing: 6) {
            ForEach(Weekday.allCases) { day in
                let isOn = form.weekdays.contains(day)
                Button {
                    if isOn { form.weekdays.remove(day) } else { form.weekdays.insert(day) }
                } label: {
                    Text(day.shortName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isOn ? Theme.surface : Theme.text)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(isOn ? Theme.accent : Theme.surfaceAlt, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(day.longName)
                .accessibilityAddTraits(isOn ? .isSelected : [])
                .accessibilityIdentifier("weekday-\(day.shortName)")
            }
        }
        .id(id)
        Toggle("Endet am", isOn: $form.hasEnd)
        if form.hasEnd {
            DatePicker("Letzter Tag", selection: $form.endDate, in: form.date..., displayedComponents: .date)
        }
        Toggle("Nicht in den Ferien", isOn: $form.skipHolidays)
    }
}
