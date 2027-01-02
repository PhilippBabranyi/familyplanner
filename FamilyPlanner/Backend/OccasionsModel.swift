import Foundation

/// The occasions of the family: loading, saving and deleting. The list is kept for the start page as well.
@MainActor
final class OccasionsModel: ObservableObject {
    @Published private(set) var occasions: [Occasion] = []
    @Published private(set) var errorMessage: String?
    /// True as soon as the list has been filled once (also from the kept answers).
    @Published private(set) var hasLoaded = false
    /// The name of the occasion that was just deleted, as long as it can still be taken back.
    @Published var undoOffer: String?
    var removedOccasion: OccasionDraft?

    private let source: FamilyDataSource
    private let now: () -> Date

    init(source: FamilyDataSource, now: @escaping () -> Date = Date.init) {
        self.source = source
        self.now = now
    }

    func load() async {
        occasions = await source.loadOccasions()
        hasLoaded = true
    }

    /// Fills the list from the answers kept on the phone, before the real load has asked the server.
    func loadFromCache() async {
        guard !hasLoaded else { return }
        let kept = await CacheFirst.run { await source.loadOccasions() }
        guard !hasLoaded, !kept.isEmpty else { return }
        occasions = kept
        hasLoaded = true
    }

    /// The occasions with the next one first.
    var sorted: [Occasion] { OccasionPlan.sorted(occasions, from: now()) }

    /// The list on the page: filtered by the search text and in the chosen order.
    func visible(matching query: String, order: OccasionOrder) -> [Occasion] {
        OccasionPlan.visible(occasions, matching: query, order: order, from: now())
    }

    func dayText(_ occasion: Occasion) -> String { occasion.dayText(from: now()) }

    @discardableResult
    func save(_ draft: OccasionDraft) async -> Bool {
        guard draft.isValid else { return false }
        do {
            try await source.saveOccasion(draft)
        } catch {
            errorMessage = MissingMigration.message(tr(
                "Der Anlass konnte nicht gespeichert werden.",
                "The occasion could not be saved."
            ), error: error)
            return false
        }
        errorMessage = nil
        await load()
        return true
    }

    /// Saves several new occasions at once (the import from the contacts). Returns how many were saved; the list is
    /// loaded once at the end. If one fails the rest is not tried and the error is shown.
    func saveAll(_ drafts: [OccasionDraft]) async -> Int {
        var saved = 0
        for draft in drafts where draft.isValid {
            do {
                try await source.saveOccasion(draft)
                saved += 1
            } catch {
                errorMessage = MissingMigration.message(tr(
                    "Nicht alle Anlässe konnten gespeichert werden.",
                    "Not all occasions could be saved."
                ), error: error)
                break
            }
        }
        if saved > 0 { await load() }
        return saved
    }

    @discardableResult
    func delete(id: String) async -> Bool {
        let removed = occasions.first { $0.id == id }
        do {
            try await source.deleteOccasion(id: id)
        } catch {
            errorMessage = tr("Der Anlass konnte nicht gelöscht werden.", "The occasion could not be deleted.")
            return false
        }
        errorMessage = nil
        await load()
        if let removed {
            var draft = OccasionDraft(removed)
            draft.id = nil
            removedOccasion = draft
            undoOffer = removed.name
        }
        return true
    }
}
