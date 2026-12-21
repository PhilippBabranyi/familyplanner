import SwiftUI

/// Finished tasks that left the lists. Nothing is deleted; a task can be reopened from here.
struct ArchivedTasksView: View {
    @ObservedObject var model: TasksViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            Text("Archiv")
                .font(Theme.display(32))
                .foregroundStyle(Theme.text)
                .listCard(top: 24)
            ForEach(model.board.archivedTasks) { task in
                CompactTaskRow(task: task, actionTitle: "Wieder öffnen") { Task { await model.advance(task.id) } }
                    .listCard()
            }
            if model.board.archivedTasks.isEmpty {
                Text("Das Archiv ist leer.")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, minHeight: 90)
                    .listCard()
            }
            listEnd()
        }
        .screenList()
        .accessibilityIdentifier("screen-archive")
        .background(Theme.background)
        .overlay(alignment: .topTrailing) {
            Button("Fertig") { dismiss() }
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .padding(20)
        }
    }
}
