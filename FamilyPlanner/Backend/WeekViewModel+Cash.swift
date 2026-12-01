import Foundation

@MainActor
extension WeekViewModel {
    /// Marks the cash of an entry as at hand, or takes the mark away again.
    func setCashReady(_ entry: CashEntry, ready: Bool) async -> Bool {
        guard let sourceId = entry.sourceId, let dayText = entry.dayText else { return false }
        return await change("Die Markierung konnte nicht gespeichert werden.") {
            try await $0.setCashReady(sourceId: sourceId, day: dayText, ready: ready)
        }
    }
}
