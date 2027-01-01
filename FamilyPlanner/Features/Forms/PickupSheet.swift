import SwiftUI

/// Pickup times per weekday and the holidays during which there is no pickup.
struct PickupSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var model: WeekViewModel

    @State private var enabled: Set<Weekday>
    @State private var times: [Weekday: Date]
    @State private var holidayName = ""
    @State private var holidayStart = Date()
    @State private var holidayEnd = Date()
    @State private var remindMinutes: Int
    @State private var alarmMinutes: Int?
    @State private var isSaving = false
    @State private var rhythmStart = Date()
    @State private var bringTexts: [Weekday: String]
    /// The child whose pickup is edited. Several children each have their own times and notes.
    @State private var childId: String?

    init(model: WeekViewModel) {
        self.model = model
        let first = model.children.first?.id
        _childId = State(initialValue: first)
        let pickups = model.calendarData(for: first).pickups
        _enabled = State(initialValue: Set(pickups.keys))
        var initial: [Weekday: Date] = [:]
        for day in Weekday.allCases {
            initial[day] = FormDates.date(from: pickups[day] ?? .at(15, 20))
        }
        _times = State(initialValue: initial)
        _remindMinutes = State(initialValue: model.calendarData(for: first).remindMinutes)
        _alarmMinutes = State(initialValue: model.calendarData(for: first).pickupAlarmMinutes)
        _bringTexts = State(initialValue: model.rhythmTexts(on: Date(), child: first))
    }

    var body: some View {
        NavigationStack {
            Form {
                if let message = model.errorMessage {
                    Section {
                        Text(message).font(.app(.detail, .semibold))
                        if let detail = model.errorDetail {
                            Text(detail).font(.app(.small)).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("pickup-error")
                }
                if model.children.count > 1 {
                    Section {
                        Picker(tr("Kind", "Child"), selection: $childId) {
                            ForEach(model.children) { child in
                                Text(child.name).tag(Optional(child.id))
                            }
                        }
                        .pickerStyle(.segmented)
                        .accessibilityIdentifier("pickup-child")
                        .onChange(of: childId) { _, _ in reload() }
                    }
                }
                Section(tr("Abholzeiten", "Pickup times")) {
                    ForEach(Weekday.allCases) { day in
                        HStack {
                            Toggle(day.longName, isOn: binding(for: day))
                                .accessibilityIdentifier("pickup-\(day.shortName)")
                            if enabled.contains(day) {
                                DatePicker("", selection: timeBinding(for: day), displayedComponents: .hourAndMinute)
                                    .labelsHidden()
                            }
                        }
                    }
                }
                Section {
                    Picker(tr("Erinnerung", "Reminder"), selection: $remindMinutes) {
                        ForEach(reminderChoices, id: \.self) { minutes in
                            Text("\(minutes) \(tr("Minuten vorher", "minutes before"))").tag(minutes)
                        }
                    }
                    .accessibilityIdentifier("pickup-remind")
                } footer: {
                    Text(tr("Die Person, die an dem Tag abholt, bekommt dann die Nachricht „Zeit zum Losfahren“.",
                            "The person picking up that day then gets the message „Time to leave“."))
                }
                AlarmFields(
                    minutes: $alarmMinutes,
                    available: true,
                    unavailableHint: ""
                )
                bringSection
                holidaySection
            }
            .softFormStyle()
            .navigationTitle(tr("Abholung", "Pickup"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("Abbrechen", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Sichern", "Save"), action: save)
                        .disabled(isSaving)
                        .accessibilityIdentifier("pickup-save")
                }
            }
        }
    }

    /// The usual lead times, plus the stored one if it is something else.
    private var reminderChoices: [Int] {
        Array(Set([10, 15, 20, 30, 45, 60, 90, remindMinutes])).sorted()
    }

    /// What to take along on which weekday. Changing it starts a new rhythm from a date; earlier days keep theirs.
    private var bringSection: some View {
        Section {
            DatePicker(tr("Gilt ab", "From"), selection: $rhythmStart, displayedComponents: .date)
                .accessibilityIdentifier("bring-from")
                .onChange(of: rhythmStart) { _, date in bringTexts = model.rhythmTexts(on: date, child: childId) }
            ForEach(Weekday.allCases) { day in
                HStack {
                    Text(day.shortName).frame(width: 36, alignment: .leading).foregroundStyle(Theme.muted)
                    TextField(tr("nichts", "nothing"), text: bringBinding(for: day))
                        .accessibilityIdentifier("bring-\(day.shortName)")
                }
            }
        } header: {
            Text(tr("Mitnehmen", "Bring along"))
        } footer: {
            Text(tr("Zum Beispiel „Buch zurückbringen“. Am Morgen um 7:30 kommt dazu eine Erinnerung. "
                      + "Ändert sich der Rhythmus, wähle das Datum, ab dem es gilt: frühere Tage bleiben, wie sie "
                      + "waren.",
                    "For example „return book“. A reminder comes in the morning at 7:30. If the rhythm changes, "
                      + "pick the date it applies from: earlier days stay as they were."))
        }
    }

    private func bringBinding(for day: Weekday) -> Binding<String> {
        Binding(get: { bringTexts[day] ?? "" }, set: { bringTexts[day] = $0 })
    }

    private var holidaySection: some View {
        Section {
            ForEach(model.data.holidays) { holiday in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(holiday.name)
                        Text("\(DueText.short(holiday.startsOn)) – \(DueText.short(holiday.endsOn))")
                            .font(.footnote)
                            .foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    Button {
                        Task { _ = await model.deleteHoliday(id: holiday.id) }
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(tr("Ferien löschen", "Delete holiday"))
                }
            }
            TextField(tr("Name (z. B. Sommerferien)", "Name (e.g. summer holidays)"), text: $holidayName)
                .accessibilityIdentifier("holiday-name")
            DatePicker(tr("Von", "From"), selection: $holidayStart, displayedComponents: .date)
            DatePicker(tr("Bis", "To"), selection: $holidayEnd, in: holidayStart..., displayedComponents: .date)
            Button(tr("Ferien hinzufügen", "Add holiday"), action: addHoliday)
                .disabled(holidayName.trimmingCharacters(in: .whitespaces).isEmpty)
                .accessibilityIdentifier("holiday-add")
        } header: {
            Text(tr("Ferien", "Holidays"))
        } footer: {
            Text(tr("In den Ferien gibt es keine Abholung, und Serien mit „Nicht in den Ferien“ pausieren.",
                    "During holidays there is no pickup, and series with „Not during holidays“ pause."))
        }
    }

    private func binding(for day: Weekday) -> Binding<Bool> {
        Binding(
            get: { enabled.contains(day) },
            set: { isOn in
                if isOn { enabled.insert(day) } else { enabled.remove(day) }
            }
        )
    }

    private func timeBinding(for day: Weekday) -> Binding<Date> {
        Binding(
            get: { times[day] ?? Date() },
            set: { times[day] = $0 }
        )
    }

    /// Shows the times, the reminder and the notes of the chosen child.
    private func reload() {
        let data = model.calendarData(for: childId)
        enabled = Set(data.pickups.keys)
        var loaded: [Weekday: Date] = [:]
        for day in Weekday.allCases {
            loaded[day] = FormDates.date(from: data.pickups[day] ?? .at(15, 20))
        }
        times = loaded
        remindMinutes = data.remindMinutes
        alarmMinutes = data.pickupAlarmMinutes
        bringTexts = model.rhythmTexts(on: rhythmStart, child: childId)
    }

    private func save() {
        isSaving = true
        model.clearMessages()
        var result: [Weekday: TimeOfDay] = [:]
        for day in enabled {
            result[day] = FormDates.time(from: times[day] ?? Date())
        }
        Task {
            let timesSaved = await model.savePickups(result, remindMinutes: remindMinutes, child: childId)
            let notesSaved = await model.saveRhythm(from: rhythmStart, texts: bringTexts, child: childId)
            let alarmSaved = await model.savePickupAlarm(minutes: alarmMinutes, child: childId)
            if timesSaved && notesSaved && alarmSaved {
                model.announceSaved()
                dismiss()
            }
            isSaving = false
        }
    }

    private func addHoliday() {
        let name = holidayName
        let start = FormDates.iso(holidayStart)
        let end = FormDates.iso(max(holidayStart, holidayEnd))
        Task {
            if await model.addHoliday(name: name, startsOn: start, endsOn: end) {
                holidayName = ""
            }
        }
    }
}
