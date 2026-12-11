import Foundation

@MainActor
extension WeekViewModel {
    /// The appointments that would fall into this absence, for the question what to do with them.
    func affectedAppointments(by draft: AbsenceDraft) -> [AffectedAppointment] {
        AbsencePlanner.affected(by: draft, in: data, calendar: calendar)
    }

    /// Saves the absence and applies the decision for each appointment (no decision: it stays).
    func saveAbsence(_ draft: AbsenceDraft, decisions: [String: AbsenceDecision]) async -> Bool {
        var clean = draft
        clean.label = draft.label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.isValid else { return false }
        let affected = affectedAppointments(by: clean)
        return await change("Die Abwesenheit konnte nicht gespeichert werden.") { source in
            try await source.saveAbsence(clean)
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
        await change("Die Abwesenheit konnte nicht gelöscht werden.") { try await $0.deleteAbsence(id: id) }
    }
}
