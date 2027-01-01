import SwiftUI

/// What the task form needs for recurring tasks.
struct TaskSeriesActions {
    let save: (TaskSeriesDraft) async -> Bool
    let load: (String) async -> TaskSeriesDraft?
    let end: (String) async -> Bool
}

/// Form for changing an existing recurring task: what it looks like and how often it comes back.
struct TaskSeriesFormView: View {
    @Environment(\.dismiss) private var dismiss

    let members: [Member]
    let onSave: (TaskSeriesDraft) async -> Bool

    private let original: TaskSeriesDraft
    @State private var title: String
    @State private var assigneeId: String?
    @State private var startsOn: Date
    @State private var hasTime: Bool
    @State private var time: Date
    @State private var cash: String
    @State private var rhythm: RhythmSettings
    @State private var isSaving = false

    init(series: TaskSeriesDraft, members: [Member], onSave: @escaping (TaskSeriesDraft) async -> Bool) {
        original = series
        self.members = members
        self.onSave = onSave
        _title = State(initialValue: series.title)
        _assigneeId = State(initialValue: series.assigneeId)
        _startsOn = State(initialValue: FormDates.date(fromISO: series.startsOn) ?? Date())
        let parsed = series.dueTime.flatMap { TimeOfDay(databaseValue: $0) }
        _hasTime = State(initialValue: parsed != nil)
        _time = State(initialValue: parsed.map { FormDates.date(from: $0) } ?? FormDates.date(from: .at(9, 0)))
        _cash = State(initialValue: FormDates.text(fromCents: series.cashCents))
        _rhythm = State(initialValue: RhythmSettings(from: series))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    FormTitleField(prompt: tr("Was ist zu tun?", "What needs doing?"), text: $title,
                                   identifier: "series-title")
                }
                Section(tr("Wiederholung", "Repetition")) {
                    DatePicker(tr("Ab", "From"), selection: $startsOn, displayedComponents: .date)
                    RhythmFields(settings: $rhythm, startsOn: startsOn)
                }
                Section(tr("Wer macht das?", "Who will do it?")) {
                    PersonChips(noneTitle: tr("Niemand", "Nobody"), members: members, selection: $assigneeId,
                                identifier: "series")
                }
                Section(tr("Mehr, nur wenn nötig", "More, only if needed")) {
                    Toggle(isOn: $hasTime) { FormLineLabel(title: tr("Uhrzeit", "Time"), systemImage: "clock") }
                    if hasTime {
                        DatePicker(tr("Um", "At"), selection: $time, displayedComponents: .hourAndMinute)
                    }
                    FormLine(title: tr("Bargeld", "Cash"), systemImage: "eurosign", empty: tr("keins", "none"),
                             text: $cash, unit: "€")
                        .keyboardType(.decimalPad)
                }
                Section {
                    Text(tr("Beim Sichern werden die noch offenen, künftigen Aufgaben dieser Wiederholung neu "
                              + "angelegt. Erledigte bleiben, wie sie sind.",
                            "On saving, the still-open future tasks of this repetition are recreated. Done ones "
                              + "stay as they are."))
                        .font(.app(.small))
                        .foregroundStyle(Theme.muted)
                }
            }
            .softFormStyle()
            .navigationTitle(tr("Wiederholung", "Repetition"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("Abbrechen", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Sichern", "Save"), action: save)
                        .disabled(!draft.isValid || isSaving)
                        .accessibilityIdentifier("series-save")
                }
            }
        }
    }

    private var draft: TaskSeriesDraft {
        var series = original
        series.title = title
        series.assigneeId = assigneeId
        series.startsOn = FormDates.iso(startsOn)
        series.dueTime = hasTime ? FormDates.time(from: time).description : nil
        series.cashCents = FormDates.cents(from: cash)
        rhythm.fill(&series)
        return series
    }

    private func save() {
        isSaving = true
        let series = draft
        Task {
            if await onSave(series) {
                Haptics.saved()
                dismiss()
            }
            isSaving = false
        }
    }
}
