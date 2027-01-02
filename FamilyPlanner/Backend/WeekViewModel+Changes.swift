import Foundation

/// Carries out a confirmed cancellation or new time on the appointment that is already in the planner.
@MainActor
extension WeekViewModel {
    /// Nil if it worked, otherwise what to tell the person.
    func apply(_ suggestion: InboxSuggestion) async -> String? {
        guard suggestion.kind.changesAnAppointment, let target = suggestion.target else {
            return tr("Dieser Vorschlag ändert keinen Termin.", "This suggestion doesn't change any appointment.")
        }
        await load()
        // The server sends ids in lower case, the app keeps them in upper case.
        guard let item = data.items.first(where: { $0.id.caseInsensitiveCompare(target.itemId) == .orderedSame })
        else {
            return tr(
                "Den Termin „\(target.title)“ gibt es nicht mehr.",
                "The appointment “\(target.title)” no longer exists."
            )
        }
        let done: Bool
        if suggestion.kind == .cancel {
            done = await change(tr(
                "Die Absage konnte nicht gespeichert werden.",
                "The cancellation could not be saved."
            )) {
                try await $0.setCancelled(itemId: item.id, day: target.onDate, cancelled: true)
            }
        } else {
            done = await move(item, from: target.onDate, to: suggestion)
        }
        return done ? nil : errorMessage
    }

    /// A single appointment is changed. Of a series only the one day moves: it is marked as cancelled and a single
    /// appointment takes its place.
    private func move(
        _ item: StoredCalendarItem,
        from oldDay: String,
        to suggestion: InboxSuggestion
    ) async -> Bool {
        let newDay = suggestion.date ?? oldDay
        let newTime = suggestion.time ?? item.time
        var draft = item.restoreDraft
        draft.startsOn = newDay
        draft.time = newTime
        let failure = tr("Die Verschiebung konnte nicht gespeichert werden.", "The move could not be saved.")
        guard item.isSeries else {
            draft.id = item.id
            return await change(failure) { try await $0.saveCalendarItem(draft) }
        }
        draft.weekdays = []
        draft.repeatUntil = nil
        draft.skipHolidays = false
        // A second try after a half-finished one must not add the appointment twice.
        let exists = data.items.contains {
            !$0.isSeries && $0.title == item.title && $0.startsOn == newDay && $0.time == newTime
        }
        return await change(failure) {
            if !exists { try await $0.saveCalendarItem(draft) }
            try await $0.setCancelled(itemId: item.id, day: oldDay, cancelled: true)
        }
    }
}
