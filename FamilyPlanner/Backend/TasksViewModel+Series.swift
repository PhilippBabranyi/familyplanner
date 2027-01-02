import Foundation

extension TasksViewModel {
    func loadSeries(id: String) async -> TaskSeriesDraft? {
        try? await source.loadTaskSeries(id: id)
    }

    /// Saves a new or changed series. The tasks of the coming weeks are created by the database, so the list is
    /// reloaded afterwards.
    func saveSeries(_ draft: TaskSeriesDraft) async -> Bool {
        var clean = draft
        clean.title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.isValid else { return false }
        return await perform(tr(
            "Die Wiederholung konnte nicht gespeichert werden.",
            "The recurrence could not be saved."
        )) { try await $0.saveTaskSeries(clean) }
    }

    func deleteSeries(id: String) async -> Bool {
        await perform(tr(
            "Die Wiederholung konnte nicht beendet werden.",
            "The recurrence could not be ended."
        )) { try await $0.deleteTaskSeries(id: id) }
    }
}
