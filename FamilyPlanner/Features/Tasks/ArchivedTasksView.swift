import SwiftUI

/// Finished tasks that left the lists. Nothing is deleted; taking the tick away brings a task back.
struct ArchivedTasksView: View {
    @ObservedObject var model: TasksViewModel
    /// `yyyy-MM-dd`
    let today: String
    @Environment(\.dismiss) private var dismiss
    @State private var editor: TaskEditorTarget?

    var body: some View {
        NavigationStack {
            List {
                let tasks = model.board.archivedTasks
                ForEach(tasks) { task in
                    EntryRow(
                        look: EntryLook(task, today: today, showsPerson: true), identifier: task.id,
                        tick: { Task { _ = await model.reopen(id: task.id) } },
                        open: { editor = TaskEditorTarget(task: task) }
                    )
                    .cardPiece(isFirst: task.id == tasks.first?.id, isLast: task.id == tasks.last?.id)
                    .listCard()
                }
                if tasks.isEmpty {
                    Text(tr("Das Archiv ist leer.", "The archive is empty."))
                        .font(.app(.detail))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, minHeight: 90)
                        .listCard()
                }
            }
            .screenList(spacing: 0)
            .accessibilityIdentifier("screen-archive")
            .background(Theme.background)
            .navigationTitle(tr("Archiv", "Archive"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(tr("Fertig", "Done")) { dismiss() } }
            }
            .sheet(item: $editor) {
                TaskFormSheet(model: model, target: $0, today: FormDates.date(fromISO: today) ?? Date())
            }
        }
    }
}
