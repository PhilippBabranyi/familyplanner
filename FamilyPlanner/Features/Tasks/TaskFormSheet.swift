import SwiftUI

/// What the task form is opened for: an existing task, or nothing for a new one.
struct TaskEditorTarget: Identifiable {
    let id = UUID()
    let task: TaskItem?
}

/// Loads the family members, then shows the task form.
struct TaskFormSheet: View {
    @ObservedObject var model: TasksViewModel
    let target: TaskEditorTarget
    /// For "Heute" and "Morgen".
    let today: Date
    @State private var members: [Member] = []

    var body: some View {
        TaskFormView(
            existing: target.task,
            today: today,
            members: members,
            onSave: { await model.save($0) },
            onDelete: { await model.delete(id: $0) },
            series: TaskSeriesActions(
                save: { await model.saveSeries($0) },
                load: { await model.loadSeries(id: $0) },
                end: { await model.deleteSeries(id: $0) }
            )
        )
        .task { members = await model.members() }
    }
}
