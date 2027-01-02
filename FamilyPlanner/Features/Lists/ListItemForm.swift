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
                    FormTitleField(prompt: tr("Name", "Name"), text: $draft.name, identifier: "list-form-name")
                    FormLine(title: tr("Menge", "Amount"), systemImage: "number", empty: tr("z. B. 3x", "e.g. 3x"),
                             text: $draft.quantity)
                    FormLine(title: tr("Notiz", "Note"), systemImage: "text.alignleft", empty: tr("keine", "none"),
                             text: $draft.note)
                }
                Section(tr("Überschrift", "Heading")) {
                    TextField(tr("z. B. Kleidung", "e.g. Clothing"), text: $draft.section)
                    if !sections.isEmpty {
                        Picker(tr("Vorhandene", "Existing"), selection: $draft.section) {
                            Text(tr("Keine", "None")).tag("")
                            ForEach(sections, id: \.self) { Text(ListHeading.display($0)).tag($0) }
                        }
                    }
                }
                if !members.isEmpty {
                    Section(tr("Für wen", "For whom")) {
                        PersonChips(
                            noneTitle: tr("Niemand", "Nobody"), members: members, selection: $draft.assigneeId,
                            identifier: "list"
                        )
                    }
                }
            }
            .softFormStyle()
            .navigationTitle(existing == nil ? tr("Neuer Eintrag", "New entry") : tr("Eintrag", "Entry"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Abbrechen", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Sichern", "Save")) { save() }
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
