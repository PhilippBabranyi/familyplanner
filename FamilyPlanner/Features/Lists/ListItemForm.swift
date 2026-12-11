import SwiftUI

/// Which item the form edits; `item` is nil for a new one.
struct ListItemTarget: Identifiable {
    let id = UUID()
    let item: CustomListItem?
}

/// Sheet for a list item: name, amount, note, heading and the person it is for.
struct ListItemForm: View {
    @Environment(\.dismiss) private var dismiss
    /// The item to change, nil for a new one.
    var existing: CustomListItem?
    /// The headings of the list so far, offered as a quick choice.
    let sections: [String]
    let members: [Member]
    let onSave: (CustomListItemDraft) async -> Bool

    @State private var draft: CustomListItemDraft
    @State private var isSaving = false

    init(
        existing: CustomListItem? = nil, sections: [String], members: [Member],
        onSave: @escaping (CustomListItemDraft) async -> Bool
    ) {
        self.existing = existing
        self.sections = sections
        self.members = members
        self.onSave = onSave
        _draft = State(initialValue: existing?.draft ?? CustomListItemDraft())
    }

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
            .navigationTitle(existing == nil ? "Neuer Eintrag" : "Eintrag bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(existing == nil ? "Hinzufügen" : "Sichern") { save() }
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
