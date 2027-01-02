import Foundation

// The school holidays of the week view: entered and removed like other changes.

@MainActor
extension WeekViewModel {
    func addHoliday(name: String, startsOn: String, endsOn: String) async -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, startsOn <= endsOn else { return false }
        return await change(tr("Die Ferien konnten nicht gespeichert werden.", "The holidays could not be saved.")) {
            try await $0.addHoliday(name: trimmed, startsOn: startsOn, endsOn: endsOn)
        }
    }

    func deleteHoliday(id: String) async -> Bool {
        let failure = tr("Die Ferien konnten nicht gelöscht werden.", "The holidays could not be deleted.")
        return await change(failure) { try await $0.deleteHoliday(id: id) }
    }
}
