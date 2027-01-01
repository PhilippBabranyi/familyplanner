import SwiftUI

/// Sheet for an occasion: who or what, which kind, the day (the year of birth is optional) and how many days before
/// the reminder comes.
struct OccasionFormSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var model: OccasionsModel
    @State private var draft: OccasionDraft
    @State private var yearText: String
    @State private var isSaving = false

    /// Days before: "only on the day" and a few steps up to a month.
    static let remindChoices = [0, 1, 3, 7, 14, 30]

    init(model: OccasionsModel, target: OccasionEditorTarget) {
        self.model = model
        _draft = State(initialValue: target.occasion.map(OccasionDraft.init) ?? OccasionDraft())
        _yearText = State(initialValue: target.occasion?.year.map(String.init) ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    FormTitleField(prompt: tr("Name", "Name"), text: $draft.name, identifier: "occasion-name")
                    Picker(tr("Art", "Kind"), selection: $draft.kind) {
                        ForEach(OccasionKind.allCases) { kind in
                            Text("\(kind.symbol) \(kind.title)").tag(kind)
                        }
                    }
                    .accessibilityIdentifier("occasion-kind")
                }
                Section(tr("Tag", "Day")) {
                    Picker(tr("Monat", "Month"), selection: $draft.month) {
                        ForEach(1...12, id: \.self) { month in Text(OccasionFormat.monthNames[month - 1]).tag(month) }
                    }
                    .onChange(of: draft.month) { _, _ in draft.fitDay() }
                    .accessibilityIdentifier("occasion-month")
                    Picker(tr("Tag", "Day"), selection: $draft.day) {
                        ForEach(1...OccasionDraft.lastDay(ofMonth: draft.month), id: \.self) { Text("\($0)").tag($0) }
                    }
                    .accessibilityIdentifier("occasion-day")
                    TextField(
                        draft.kind == .birthday ? tr("Geburtsjahr (freiwillig)", "Year of birth (optional)")
                            : tr("Jahr (freiwillig)", "Year (optional)"), text: $yearText
                    )
                        .keyboardType(.numberPad)
                        .onChange(of: yearText) { _, text in draft.year = Int(text.filter(\.isNumber)) }
                        .accessibilityIdentifier("occasion-year")
                }
                Section {
                    Picker(tr("Erinnerung", "Reminder"), selection: $draft.remindDays) {
                        ForEach(Self.remindChoices, id: \.self) { days in Text(Self.remindTitle(days)).tag(days) }
                    }
                    .accessibilityIdentifier("occasion-remind")
                    if draft.kind != .deathday {
                        Toggle(tr("Geschenk-Aufgabe anlegen", "Create a gift task"), isOn: $draft.giftTask)
                            .accessibilityIdentifier("occasion-gift")
                    }
                } footer: {
                    Text(tr("Am Tag selbst kommt immer eine Erinnerung, um 8:30 Uhr. Die Geschenk-Aufgabe wird eine "
                              + "Woche vorher angelegt (oder zur Erinnerung, wenn die früher ist), bei weniger Zeit "
                              + "gleich.",
                            "A reminder always comes on the day itself, at 8:30. The gift task is created a week "
                              + "before (or at the reminder, if that is earlier), or right away if there is less "
                              + "time."))
                }
            }
            .softFormStyle()
            .navigationTitle(draft.id == nil ? tr("Neuer Anlass", "New occasion") : tr("Anlass", "Occasion"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Abbrechen", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Sichern", "Save")) { save() }
                        .disabled(!draft.isValid || isSaving)
                        .accessibilityIdentifier("occasion-save")
                }
            }
        }
    }

    static func remindTitle(_ days: Int) -> String {
        switch days {
        case 0: return tr("Nur am Tag selbst", "Only on the day itself")
        case 1: return tr("1 Tag vorher", "1 day before")
        case 7: return tr("1 Woche vorher", "1 week before")
        case 14: return tr("2 Wochen vorher", "2 weeks before")
        case 30: return tr("1 Monat vorher", "1 month before")
        default: return "\(days) \(tr("Tage vorher", "days before"))"
        }
    }

    private func save() {
        isSaving = true
        Task {
            if await model.save(draft) {
                Haptics.saved()
                dismiss()
            }
            isSaving = false
        }
    }
}
