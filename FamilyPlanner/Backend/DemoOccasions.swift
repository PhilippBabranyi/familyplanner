import Foundation

enum DemoOccasions {
    /// Invented people only.
    static let initial: [Occasion] = [
        Occasion(id: "occ-1", name: "Anna Test", kind: .birthday, month: 5, day: 17, year: 1980, remindDays: 7),
        Occasion(id: "occ-2", name: "Oma Test", kind: .deathday, month: 11, day: 2, year: nil, remindDays: 0),
        Occasion(id: "occ-3", name: "Hochzeitstag", kind: .anniversary, month: 9, day: 12, year: 2012, remindDays: 7)
    ]
}

extension DemoDataSource {
    func loadOccasions() async -> [Occasion] { occasions }

    func saveOccasion(_ draft: OccasionDraft) async throws {
        let saved = Occasion(
            id: draft.id ?? UUID().uuidString, name: draft.cleanName, kind: draft.kind, month: draft.month,
            day: draft.day, year: draft.year, remindDays: draft.remindDays, giftTask: draft.wantsGiftTask
        )
        if let index = occasions.firstIndex(where: { $0.id == saved.id }) {
            occasions[index] = saved
        } else {
            occasions.append(saved)
        }
    }

    func deleteOccasion(id: String) async throws { occasions.removeAll { $0.id == id } }

    func loadOccasionDays() async -> Int? { occasionDays }

    func setOccasionDays(_ days: Int?) async throws { occasionDays = days }

    /// Replaces the occasions of the demo (tests).
    func setOccasions(_ new: [Occasion]) { occasions = new }
}
