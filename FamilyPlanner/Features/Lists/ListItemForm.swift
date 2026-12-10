import SwiftUI

/// Sheet for a new list item: name, amount, note, heading and the person it is for.
struct ListItemForm: View {
    @Environment(\.dismiss) private var dismiss
    /// The headings of the list so far, offered as a quick choice.
    let sections: [String]
    let members: [Member]
    let onSave: (CustomListItemDraft) async -> Bool

    @State private var draft = CustomListItemDraft()
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $draft.name)
                        .accessibilityIdentifier("list-form-name")
                    TextField("Menge (z. B. 3x)", text: $draft.quantity)
                    TextField("Notiz", text: $draft.note)
                }
                Section("Überschrift") {
                    TextField("z. B. Kleidung", text: $draft.section)
                    if !sections.isEmpty {
                        Picker("Vorhandene", selection: $draft.section) {
                            Text("Keine").tag("")
                            ForEach(sections, id: \.self) { Text($0).tag($0) }
                        }
                    }
                }
                if !members.isEmpty {
                    Section("Für wen") {
                        Picker("Person", selection: $draft.assigneeId) {
                            Text("Niemand bestimmtes").tag(String?.none)
                            ForEach(members) { Text($0.name).tag(String?.some($0.id)) }
                        }
                    }
                }
            }
            .navigationTitle("Neuer Eintrag")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Hinzufügen") { save() }
                        .disabled(draft.cleaned == nil || isSaving)
                        .accessibilityIdentifier("list-form-save")
                }
            }
        }
    }

    private func save() {
        isSaving = true
        Task {
            if await onSave(draft) {
                Haptics.saved()
                dismiss()
            }
            isSaving = false
        }
    }
}
