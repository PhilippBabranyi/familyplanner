import SwiftUI

/// What is needed rarely with an open list, behind "⋯". While the entries are being put in order, the way out of that
/// stands here.
struct ListMenu: View {
    @ObservedObject var model: ListsViewModel
    let list: CustomList
    @Binding var editMode: EditMode
    @Binding var askToMakeTasks: Bool
    @Binding var change: ListChange?
    let close: () -> Void

    var body: some View {
        if editMode == .active {
            Button { withAnimation { editMode = .inactive } } label: {
                Text(tr("Fertig", "Done"))
                    .font(.app(.detail, .semibold))
                    .foregroundStyle(Theme.surface)
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                    .background(Theme.accent, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("list-reorder-done")
        } else {
            Menu {
                if model.content.items.count > 1 {
                    Button(tr("Sortieren", "Sort"), systemImage: "sparkles") {
                        Task { await model.proposeSort(for: list) }
                    }
                    Button(tr("Reihenfolge ändern", "Reorder"), systemImage: "arrow.up.arrow.down") {
                        withAnimation { editMode = .active }
                    }
                }
                if !model.content.openTaskDrafts.isEmpty {
                    Button(tr("Als Aufgaben übernehmen", "Turn into tasks"), systemImage: "checklist") {
                        askToMakeTasks = true
                    }
                }
                Section {
                    Button(tr("Umbenennen", "Rename"), systemImage: "pencil") { change = ListChange(.rename, list) }
                    Button(tr("Kopieren", "Copy"), systemImage: "doc.on.doc") { change = ListChange(.copy, list) }
                    Button(
                        list.isArchived ? tr("Wieder öffnen", "Reopen") : tr("Archivieren", "Archive"),
                        systemImage: list.isArchived ? "tray.and.arrow.up" : "archivebox"
                    ) {
                        // Decided before saving: afterwards the list already counts as archived.
                        let archiving = !list.isArchived
                        Task { if await model.setArchived(list, archiving), archiving { close() } }
                    }
                    Button(tr("Liste löschen", "Delete list"), systemImage: "trash", role: .destructive) {
                        change = ListChange(.delete, list)
                    }
                }
            } label: {
                RoundIcon(systemName: "ellipsis")
            }
            .disabled(model.isSorting)
            .accessibilityLabel(tr("Mehr zu dieser Liste", "More for this list"))
            .accessibilityIdentifier("list-more")
        }
    }
}
