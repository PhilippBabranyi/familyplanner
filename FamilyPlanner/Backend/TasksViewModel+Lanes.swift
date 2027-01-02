import Foundation

extension TasksViewModel {
    /// The running tasks by person, the list of the signed-in person first.
    var runningLanes: [PersonLane] {
        board.runningLanes(me: myName)
    }

    /// Choosing a person starts the task: it is saved with that person and shows up on their list. Everything else
    /// about the task stays as it was.
    func assign(_ id: String, to memberId: String) async -> Bool {
        guard let task = board.tasks.first(where: { $0.id == id }) else { return false }
        var draft = task.restoreDraft
        draft.id = task.id
        draft.assigneeId = memberId
        return await perform(tr(
            "Die Aufgabe konnte nicht zugeteilt werden.",
            "The task could not be assigned."
        )) { try await $0.saveTask(draft) }
    }

    /// Takes the tick of a finished task away again.
    func reopen(id: String) async -> Bool {
        await perform(tr("Die Änderung konnte nicht gespeichert werden.", "The change could not be saved.")) {
            try await $0.setTaskStatus(id: id, status: .open)
        }
    }
}
