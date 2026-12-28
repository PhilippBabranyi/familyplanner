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
                    TextField("Name", text: $draft.name)
                        .accessibilityIdentifier("occasion-name")
                    Picker("Art", selection: $draft.kind) {
                        ForEach(OccasionKind.allCases) { kind in
                            Text("\(kind.symbol) \(kind.title)").tag(kind)
                        }
                    }
                    .accessibilityIdentifier("occasion-kind")
                }
                Section("Tag") {
                    Picker("Monat", selection: $draft.month) {
                        ForEach(1...12, id: \.self) { month in Text(OccasionFormat.monthNames[month - 1]).tag(month) }
                    }
                    .onChange(of: draft.month) { _, _ in draft.fitDay() }
                    .accessibilityIdentifier("occasion-month")
                    Picker("Tag", selection: $draft.day) {
                        ForEach(1...OccasionDraft.lastDay(ofMonth: draft.month), id: \.self) { Text("\($0)").tag($0) }
                    }
                    .accessibilityIdentifier("occasion-day")
                    TextField(
                        draft.kind == .birthday ? "Geburtsjahr (freiwillig)" : "Jahr (freiwillig)", text: $yearText
                    )
                        .keyboardType(.numberPad)
                        .onChange(of: yearText) { _, text in draft.year = Int(text.filter(\.isNumber)) }
                        .accessibilityIdentifier("occasion-year")
                }
                Section {
                    Picker("Erinnerung", selection: $draft.remindDays) {
                        ForEach(Self.remindChoices, id: \.self) { days in Text(Self.remindTitle(days)).tag(days) }
                    }
                    .accessibilityIdentifier("occasion-remind")
                    if draft.kind != .deathday {
                        Toggle("Geschenk-Aufgabe anlegen", isOn: $draft.giftTask)
                            .accessibilityIdentifier("occasion-gift")
                    }
                } footer: {
                    Text("Am Tag selbst kommt immer eine Erinnerung, um 8:30 Uhr. Die Geschenk-Aufgabe wird eine "
                        + "Woche vorher angelegt (oder zur Erinnerung, wenn die früher ist).")
                }
            }
            .softFormStyle()
            .navigationTitle(draft.id == nil ? "Neuer Anlass" : "Anlass bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") { save() }
                        .disabled(!draft.isValid || isSaving)
                        .accessibilityIdentifier("occasion-save")
                }
            }
        }
    }

    static func remindTitle(_ days: Int) -> String {
        switch days {
        case 0: return "Nur am Tag selbst"
        case 1: return "1 Tag vorher"
        case 7: return "1 Woche vorher"
        case 14: return "2 Wochen vorher"
        case 30: return "1 Monat vorher"
        default: return "\(days) Tage vorher"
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
