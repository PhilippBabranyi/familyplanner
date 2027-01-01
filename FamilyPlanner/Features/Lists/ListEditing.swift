import SwiftUI

/// What is done with a whole list: it gets a new name, a copy, or it goes.
struct ListChange {
    enum Kind { case rename, copy, delete }

    let kind: Kind
    let list: CustomList
    /// The text in the question, filled with a suggestion.
    var name: String

    init(_ kind: Kind, _ list: CustomList) {
        self.kind = kind
        self.list = list
        name = kind == .copy ? "\(list.name) (\(tr("Kopie", "Copy")))" : list.name
    }
}

/// The questions that belong to it, the same in the overview and in the open list.
struct ListEditing: ViewModifier {
    let model: ListsViewModel
    @Binding var change: ListChange?
    /// Shows the copy.
    let open: (CustomList) -> Void
    /// The list is gone.
    var close: () -> Void = {}

    private var name: Binding<String> {
        Binding(get: { change?.name ?? "" }, set: { change?.name = $0 })
    }

    private func asks(_ kind: ListChange.Kind) -> Binding<Bool> {
        Binding(get: { change?.kind == kind }, set: { if !$0, change?.kind == kind { change = nil } })
    }

    func body(content: Content) -> some View {
        content
            .alert(tr("Liste umbenennen", "Rename list"), isPresented: asks(.rename), presenting: change) { change in
                TextField(tr("Name", "Name"), text: name)
                Button(tr("Sichern", "Save")) { rename(change) }
                Button(tr("Abbrechen", "Cancel"), role: .cancel) {}
            }
            .alert(tr("Liste kopieren", "Copy list"), isPresented: asks(.copy), presenting: change) { change in
                TextField(tr("Name der Kopie", "Name of the copy"), text: name)
                Button(tr("Kopieren", "Copy")) { copy(change) }
                Button(tr("Abbrechen", "Cancel"), role: .cancel) {}
            } message: { _ in
                Text(tr("Alle Einträge werden übernommen, ohne Haken.",
                        "All entries are copied, without ticks."))
            }
            .confirmationDialog(
                tr("Liste löschen?", "Delete list?"), isPresented: asks(.delete),
                titleVisibility: .visible, presenting: change
            ) { change in
                Button(tr("Löschen", "Delete"), role: .destructive) {
                    Task { if await model.delete(change.list) { close() } }
                }
                Button(tr("Abbrechen", "Cancel"), role: .cancel) {}
            } message: { change in
                Text("\(change.list.name) \(tr("mit allen Einträgen", "with all entries"))")
            }
    }

    /// The system may have taken the question away already; then what it showed last counts.
    private func typed(in shown: ListChange) -> String { change?.name ?? shown.name }

    private func rename(_ shown: ListChange) {
        let name = typed(in: shown)
        Task { await model.rename(shown.list, to: name) }
    }

    private func copy(_ shown: ListChange) {
        let name = typed(in: shown)
        Task { if let copy = await model.duplicate(shown.list, as: name) { open(copy) } }
    }
}
