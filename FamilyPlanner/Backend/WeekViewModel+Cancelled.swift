import Foundation

@MainActor
extension WeekViewModel {
    /// Marks an appointment on its day as cancelled ("ausgefallen"), or takes the mark away again.
    func setCancelled(_ item: WeekItem, cancelled: Bool) async -> Bool {
        guard let sourceId = item.sourceId, let dayText = item.dayText else { return false }
        return await change("Die Markierung konnte nicht gespeichert werden.") {
            try await $0.setCancelled(itemId: sourceId, day: dayText, cancelled: cancelled)
        }
    }
}
