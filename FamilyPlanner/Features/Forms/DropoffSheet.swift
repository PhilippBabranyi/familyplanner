import SwiftUI

/// The times of the drop-off per weekday, who brings the child as a rule, and the reminder.
struct DropoffSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var model: WeekViewModel

    @State private var childId: String?
    @State private var enabled: Set<Weekday>
    @State private var times: [Weekday: Date]
    @State private var remindMinutes: Int
    @State private var standingDriver: String?
    @State private var isSaving = false

    init(model: WeekViewModel) {
        self.model = model
        let first = model.children.first?.id
        _childId = State(initialValue: first)
        let loaded = Self.state(of: model.calendarData(for: first).dropoff)
        _enabled = State(initialValue: loaded.enabled)
        _times = State(initialValue: loaded.times)
        _remindMinutes = State(initialValue: loaded.remind)
        _standingDriver = State(initialValue: loaded.driver)
    }

    /// What the sheet shows for stored data. Nothing stored yet: Monday to Friday at 8:30.
    struct Shown {
        var enabled: Set<Weekday>
        var times: [Weekday: Date]
        var remind: Int
        var driver: String?
    }

    static func state(of data: DropoffData) -> Shown {
        let fresh = data.times.isEmpty
        let enabled: Set<Weekday> = fresh ? [.monday, .tuesday, .wednesday, .thursday, .friday] : Set(data.times.keys)
        var shown: [Weekday: Date] = [:]
        for day in Weekday.allCases {
            shown[day] = FormDates.date(from: data.times[day] ?? DropoffData.standardTime)
        }
        return Shown(enabled: enabled, times: shown, remind: data.remindMinutes, driver: data.defaultDriver)
    }

    var body: some View {
        NavigationStack {
            Form {
                if let message = model.errorMessage {
                    Section {
                        Text(message).font(.system(size: 14, weight: .semibold))
                    }
                    .accessibilityIdentifier("dropoff-error")
                }
                if model.children.count > 1 {
                    Section {
                        Picker("Kind", selection: $childId) {
                            ForEach(model.children) { child in
                                Text(child.name).tag(Optional(child.id))
                            }
                        }
                        .pickerStyle(.segmented)
                        .accessibilityIdentifier("dropoff-child")
                        .onChange(of: childId) { _, _ in reload() }
                    }
                }
                Section {
                    ForEach(Weekday.allCases) { day in
                        HStack {
                            Toggle(day.longName, isOn: binding(for: day))
                                .accessibilityIdentifier("dropoff-\(day.shortName)")
                            if enabled.contains(day) {
                                DatePicker("", selection: timeBinding(for: day), displayedComponents: .hourAndMinute)
                                    .labelsHidden()
                            }
                        }
                    }
                } header: {
                    Text("Zeiten zum Wegbringen")
                } footer: {
                    Text("Die Zeit, zu der das Kind spätestens da sein muss. In den Ferien entfällt das Wegbringen.")
                }
                Section {
                    Picker("Wer bringt weg?", selection: $standingDriver) {
                        Text("Niemand").tag(String?.none)
                        ForEach(model.accounts) { member in
                            Text(member.name).tag(Optional(member.id))
                        }
                    }
                    .accessibilityIdentifier("dropoff-standing")
                    Picker("Erinnerung", selection: $remindMinutes) {
                        ForEach(reminderChoices, id: \.self) { minutes in
                            Text("\(minutes) Minuten vorher").tag(minutes)
                        }
                    }
                    .accessibilityIdentifier("dropoff-remind")
                } footer: {
                    Text("Wer hier steht, bringt weg und bekommt die Erinnerung, solange für einen Tag niemand "
                        + "anderes eingetragen ist. Auf der Wochenseite kannst du jeden Tag ändern.")
                }
            }
            .softFormStyle()
            .navigationTitle("Wegbringen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern", action: save)
                        .disabled(isSaving)
                        .accessibilityIdentifier("dropoff-save")
                }
            }
        }
    }

    /// The usual lead times, plus the stored one if it is something else.
    private var reminderChoices: [Int] {
        Array(Set([10, 15, 20, 30, 45, 60, remindMinutes])).sorted()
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
        Binding(get: { times[day] ?? Date() }, set: { times[day] = $0 })
    }

    private func reload() {
        let loaded = Self.state(of: model.calendarData(for: childId).dropoff)
        enabled = loaded.enabled
        times = loaded.times
        remindMinutes = loaded.remind
        standingDriver = loaded.driver
    }

    private func save() {
        isSaving = true
        var chosen: [Weekday: TimeOfDay] = [:]
        for day in enabled { chosen[day] = FormDates.time(from: times[day] ?? Date()) }
        Task {
            let timesSaved = await model.saveDropoffTimes(chosen, remindMinutes: remindMinutes, child: childId)
            var driverSaved = false
            if timesSaved {
                driverSaved = await model.setDropoffDefaultDriver(memberId: standingDriver, child: childId)
            }
            isSaving = false
            if driverSaved { dismiss() }
        }
    }
}
