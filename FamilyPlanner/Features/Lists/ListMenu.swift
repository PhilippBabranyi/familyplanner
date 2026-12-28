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
                Text("Fertig")
                    .font(.system(size: 15, weight: .semibold))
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
                    Button("Sortieren", systemImage: "sparkles") { Task { await model.proposeSort(for: list) } }
                    Button("Reihenfolge ändern", systemImage: "arrow.up.arrow.down") {
                        withAnimation { editMode = .active }
                    }
                }
                if !model.content.openTaskDrafts.isEmpty {
                    Button("Als Aufgaben übernehmen", systemImage: "checklist") { askToMakeTasks = true }
                }
                Section {
                    Button("Umbenennen", systemImage: "pencil") { change = ListChange(.rename, list) }
                    Button("Kopieren", systemImage: "doc.on.doc") { change = ListChange(.copy, list) }
                    Button(
                        list.isArchived ? "Wieder öffnen" : "Archivieren",
                        systemImage: list.isArchived ? "tray.and.arrow.up" : "archivebox"
                    ) {
                        // Decided before saving: afterwards the list already counts as archived.
                        let archiving = !list.isArchived
                        Task { if await model.setArchived(list, archiving), archiving { close() } }
                    }
                    Button("Liste löschen", systemImage: "trash", role: .destructive) {
                        change = ListChange(.delete, list)
                    }
                }
            } label: {
                RoundIcon(systemName: "ellipsis")
            }
            .disabled(model.isSorting)
            .accessibilityLabel("Mehr zu dieser Liste")
            .accessibilityIdentifier("list-more")
        }
    }
}
