import Foundation

/// After a delete the entry can be taken back for a few seconds. "Taking back" saves it again as a new entry with
/// the same details (a series stays one series); only the link to the mail it came from is kept as well.
extension WeekViewModel {
    func offerUndo(of item: StoredCalendarItem) {
        undoDraft = item.restoreDraft
        undoOffer = item.title
    }

    func undoDelete() async -> Bool {
        guard let draft = undoDraft else { return false }
        let title = undoOffer
        undoDraft = nil
        undoOffer = nil
        let restored = await change("Der Termin konnte nicht wiederhergestellt werden.") {
            try await $0.saveCalendarItem(draft)
        }
        if !restored {
            undoDraft = draft
            undoOffer = title
        }
        return restored
    }

    func dismissUndo() {
        undoDraft = nil
        undoOffer = nil
    }
}

extension TasksViewModel {
    func offerUndo(of task: TaskItem) {
        undoDraft = task.restoreDraft
        undoOffer = task.title
    }

    func undoDelete() async -> Bool {
        guard let draft = undoDraft else { return false }
        let title = undoOffer
        undoDraft = nil
        undoOffer = nil
        let restored = await perform("Die Aufgabe konnte nicht wiederhergestellt werden.") {
            try await $0.saveTask(draft)
        }
        if !restored {
            undoDraft = draft
            undoOffer = title
        }
        return restored
    }

    func dismissUndo() {
        undoDraft = nil
        undoOffer = nil
    }
}
