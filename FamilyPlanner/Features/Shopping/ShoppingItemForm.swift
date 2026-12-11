import SwiftUI

/// Which item the form changes.
struct ShoppingEditTarget: Identifiable {
    let id = UUID()
    let item: ShoppingItem
}

/// Sheet to change an item of the shopping list: name, amount and category.
struct ShoppingItemForm: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: (ShoppingItemDraft) async -> Bool

    @State private var draft: ShoppingItemDraft
    @State private var isSaving = false

    init(item: ShoppingItem, onSave: @escaping (ShoppingItemDraft) async -> Bool) {
        self.onSave = onSave
        _draft = State(initialValue: ShoppingItemDraft(item))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $draft.name)
                        .accessibilityIdentifier("shopping-form-name")
                    TextField("Menge (z. B. 2 l)", text: $draft.quantity)
                }
                Section("Kategorie") {
                    Picker("Kategorie", selection: $draft.group) {
                        ForEach(ShoppingGroup.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                }
            }
            .navigationTitle("Artikel bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") { save() }
                        .disabled(draft.cleaned == nil || isSaving)
                        .accessibilityIdentifier("shopping-form-save")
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
