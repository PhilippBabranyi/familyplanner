import Foundation

@MainActor
extension WeekViewModel {
    /// Marks the cash of an entry as at hand, or takes the mark away again.
    func setCashReady(_ entry: CashEntry, ready: Bool) async -> Bool {
        guard let sourceId = entry.sourceId, let dayText = entry.dayText else { return false }
        return await change(tr("Die Markierung konnte nicht gespeichert werden.", "The mark could not be saved.")) {
            try await $0.setCashReady(sourceId: sourceId, day: dayText, ready: ready)
        }
    }

    /// Sets how long before the pickup the person who picks up gets an alarm; nil switches it off.
    func savePickupAlarm(minutes: Int?, child: String? = nil) async -> Bool {
        if calendarData(for: child).pickupAlarmMinutes == minutes { return true }
        return await change(tr("Der Wecker konnte nicht gespeichert werden.", "The alarm could not be saved.")) {
            try await $0.setPickupAlarm(minutes: minutes, child: child)
        }
    }
}
