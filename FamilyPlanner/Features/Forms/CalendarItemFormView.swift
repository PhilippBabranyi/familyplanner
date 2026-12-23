import SwiftUI

/// Form for a new or an existing calendar item, one-off or as a series.
struct CalendarItemFormView: View {
    @Environment(\.dismiss) private var dismiss

    let existing: StoredCalendarItem?
    /// The mail behind this item: the stored one, or the suggestion that is being accepted.
    private let source: MailSource?
    let members: [Member]
    let onSave: (CalendarItemDraft) async -> Bool
    let onDelete: (String) async -> Bool

    @State private var title: String
    @State private var note: String
    @State private var place: String
    @State private var date: Date
    @State private var time: Date
    @State private var isSeries: Bool
    @State private var weekdays: Set<Weekday>
    @State private var hasEnd: Bool
    @State private var endDate: Date
    @State private var skipHolidays: Bool
    @State private var assigneeId: String?
    @State private var cash: String
    @State private var alarmMinutes: Int?
    @State private var remindMinutes: Int
    @State private var isSaving = false

    init(
        existing: StoredCalendarItem?,
        defaultDate: Date,
        members: [Member],
        prefill: CalendarItemDraft? = nil,
        onSave: @escaping (CalendarItemDraft) async -> Bool,
        onDelete: @escaping (String) async -> Bool
    ) {
        self.existing = existing
        self.source = existing?.source ?? prefill?.source
        self.members = members
        self.onSave = onSave
        self.onDelete = onDelete
        // A suggestion from a mail fills the form of a new item; an existing item always wins.
        let start = FormDates.date(fromISO: existing?.startsOn ?? prefill?.startsOn) ?? defaultDate
        let end = FormDates.date(fromISO: existing?.repeatUntil)
        _title = State(initialValue: existing?.title ?? prefill?.title ?? "")
        _note = State(initialValue: existing?.note ?? prefill?.note ?? "")
        _place = State(initialValue: existing?.place ?? "")
        _date = State(initialValue: start)
        _time = State(initialValue: FormDates.date(from: existing?.time ?? prefill?.time ?? .at(9, 0)))
        _isSeries = State(initialValue: existing?.isSeries ?? false)
        _weekdays = State(initialValue: existing?.weekdays ?? [])
        _hasEnd = State(initialValue: end != nil)
        _endDate = State(initialValue: end ?? Calendar.current.date(byAdding: .month, value: 3, to: start) ?? start)
        _skipHolidays = State(initialValue: existing?.skipHolidays ?? false)
        _assigneeId = State(initialValue: existing?.assigneeId ?? prefill?.assigneeId)
        _cash = State(initialValue: FormDates.text(fromCents: existing?.cashCents ?? prefill?.cashCents))
        _alarmMinutes = State(initialValue: existing?.alarmMinutes)
        _remindMinutes = State(initialValue: existing?.remindMinutes ?? ReminderChoice.standard)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Titel", text: $title)
                        .accessibilityIdentifier("item-title")
                    TextField("Notiz (z. B. Buch mitnehmen)", text: $note, axis: .vertical)
                        .lineLimit(1...4)
                        .accessibilityIdentifier("item-note")
                    TextField("Ort (z. B. Schwimmbad Essen)", text: $place)
                        .accessibilityIdentifier("item-place")
                    PersonPicker(title: "Für", noneLabel: "Alle", members: members, selection: $assigneeId)
                }
                Section {
                    DatePicker(isSeries ? "Ab" : "Tag", selection: $date, displayedComponents: .date)
                    DatePicker("Uhrzeit", selection: $time, displayedComponents: .hourAndMinute)
                    Toggle("Wiederholen (Serie)", isOn: $isSeries)
                        .accessibilityIdentifier("item-series")
                }
                if isSeries {
                    seriesSection
                }
                Section {
                    Picker("Erinnerung", selection: $remindMinutes) {
                        ForEach(ReminderChoice.all, id: \.self) { Text(ReminderChoice.title($0)).tag($0) }
                    }
                    .accessibilityIdentifier("item-reminder")
                } footer: {
                    Text("Eine Push für alle, die der Termin betrifft.")
                }
                AlarmFields(
                    minutes: $alarmMinutes,
                    available: AlarmFields.ringsFor(assigneeId),
                    unavailableHint: "Wähle oben eine Person aus, dann kannst du einen Wecker stellen."
                )
                Section("Bargeld") {
                    TextField("Betrag in € (optional)", text: $cash)
                        .keyboardType(.decimalPad)
                }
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
            .softFormStyle()
            .navigationTitle(existing == nil ? "Neuer Termin" : "Termin")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern", action: save)
                        .disabled(!canSave || isSaving)
                        .accessibilityIdentifier("item-save")
                }
            }
        }
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty && (!isSeries || !weekdays.isEmpty)
    }

    private var seriesSection: some View {
        Section("Serie") {
            HStack(spacing: 6) {
                ForEach(Weekday.allCases) { day in
                    let isOn = weekdays.contains(day)
                    Button {
                        if isOn { weekdays.remove(day) } else { weekdays.insert(day) }
                    } label: {
                        Text(day.shortName)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(isOn ? Theme.surface : Theme.text)
                            .frame(maxWidth: .infinity, minHeight: 38)
                            .background(isOn ? Theme.accent : Theme.surfaceAlt, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(day.longName)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                    .accessibilityIdentifier("weekday-\(day.shortName)")
                }
            }
            Toggle("Endet am", isOn: $hasEnd)
            if hasEnd {
                DatePicker("Letzter Tag", selection: $endDate, in: date..., displayedComponents: .date)
            }
            Toggle("Nicht in den Ferien", isOn: $skipHolidays)
        }
    }

    private func save() {
        isSaving = true
        let draft = CalendarItemDraft(
            id: existing?.id,
            title: title,
            note: note,
            startsOn: FormDates.iso(date),
            time: FormDates.time(from: time),
            weekdays: isSeries ? weekdays : [],
            repeatUntil: isSeries && hasEnd ? FormDates.iso(endDate) : nil,
            skipHolidays: isSeries && skipHolidays,
            assigneeId: assigneeId,
            cashCents: FormDates.cents(from: cash),
            alarmMinutes: AlarmFields.ringsFor(assigneeId) ? alarmMinutes : nil,
            source: existing == nil ? source : nil,
            place: place,
            remindMinutes: remindMinutes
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
