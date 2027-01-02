import Foundation

@MainActor
extension WeekViewModel {
    /// The appointments that would fall into this absence, for the question what to do with them.
    func affectedAppointments(by draft: AbsenceDraft) -> [AffectedAppointment] {
        AbsencePlanner.affected(by: draft, in: data, calendar: calendar)
    }

    /// The open tasks with a date in this absence, for the question what to do with them.
    func affectedTasks(by draft: AbsenceDraft) async -> [AffectedTask] {
        guard let board = try? await source.loadTasks() else { return [] }
        return AbsencePlanner.affectedTasks(by: draft, in: board.tasks)
    }

    /// A note on how the absence meets the school holidays, nil if there is nothing to say.
    func holidayHint(for draft: AbsenceDraft) -> String? {
        AbsencePlanner.holidayHint(for: draft, holidays: data.holidays, calendar: calendar)
    }

    /// Saves the absence and applies the decision for each appointment and task (no decision: it stays).
    func saveAbsence(
        _ draft: AbsenceDraft, decisions: [String: AbsenceDecision], taskDecisions: [String: TaskDecision] = [:]
    ) async -> Bool {
        var clean = draft
        clean.label = draft.label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.isValid else { return false }
        let affected = affectedAppointments(by: clean)
        let returnDay = AbsencePlanner.returnDay(of: clean, calendar: calendar)
        return await change(tr(
            "Die Abwesenheit konnte nicht gespeichert werden.",
            "The absence could not be saved."
        )) { source in
            try await source.saveAbsence(clean)
            if taskDecisions.values.contains(.moveToReturn), let returnDay {
                // The tasks are read again, so that what was changed meanwhile is not overwritten.
                for task in try await source.loadTasks().tasks where taskDecisions[task.id] == .moveToReturn {
                    var moved = task.restoreDraft
                    moved.id = task.id
                    moved.dueOn = returnDay
                    try await source.saveTask(moved)
                }
            }
            for appointment in affected {
                switch decisions[appointment.id] ?? .keep {
                case .keep:
                    continue
                case .cancel:
                    try await source.setCancelled(itemId: appointment.itemId, day: appointment.day, cancelled: true)
                case .delete where !appointment.isSeries:
                    try await source.deleteCalendarItem(id: appointment.itemId)
                case .delete:
                    // A series is never deleted from here; the day is marked instead.
                    try await source.setCancelled(itemId: appointment.itemId, day: appointment.day, cancelled: true)
                }
            }
        }
    }

    func deleteAbsence(id: String) async -> Bool {
        await change(tr(
            "Die Abwesenheit konnte nicht gelöscht werden.",
            "The absence could not be deleted."
        )) { try await $0.deleteAbsence(id: id) }
    }

    /// The lists that can serve as a template for the packing list (all of them, the family decides).
    func packingTemplates() async -> [CustomList] {
        (try? await source.loadLists()) ?? []
    }

    /// Makes the packing list of a trip: empty, or as a copy of `template` with nothing ticked off.
    @discardableResult
    func createPackingList(forTrip label: String, copying template: CustomList? = nil) async -> Bool {
        await change(tr(
            "Die Packliste konnte nicht angelegt werden.",
            "The packing list could not be created."
        )) { source in
            var drafts: [CustomListItemDraft] = []
            if let template {
                drafts = CustomListContent(items: try await source.loadListItems(listId: template.id)).templateCopy
            }
            let list = try await source.createList(name: PackingList.name(forTrip: label), kind: .packing)
            for draft in drafts { _ = try await source.addListItem(listId: list.id, draft: draft) }
        }
    }
}
