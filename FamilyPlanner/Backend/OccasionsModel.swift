import Foundation

/// The occasions of the family: loading, saving and deleting. The list is kept for the start page as well.
@MainActor
final class OccasionsModel: ObservableObject {
    @Published private(set) var occasions: [Occasion] = []
    @Published private(set) var errorMessage: String?
    /// True as soon as the list has been filled once (also from the kept answers).
    @Published private(set) var hasLoaded = false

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

    /// What the start page shows: today, and the next few days.
    var comingUp: [Occasion] { OccasionPlan.upcoming(occasions, from: now(), within: Self.startDays) }

    /// The start page looks this many days ahead (today included).
    static let startDays = 3

    func dayText(_ occasion: Occasion) -> String { occasion.dayText(from: now()) }

    @discardableResult
    func save(_ draft: OccasionDraft) async -> Bool {
        guard draft.isValid else { return false }
        do {
            try await source.saveOccasion(draft)
        } catch {
            errorMessage = MissingMigration.message("Der Anlass konnte nicht gespeichert werden.", error: error)
            return false
        }
        errorMessage = nil
        await load()
        return true
    }

    @discardableResult
    func delete(id: String) async -> Bool {
        do {
            try await source.deleteOccasion(id: id)
        } catch {
            errorMessage = "Der Anlass konnte nicht gelöscht werden."
            return false
        }
        errorMessage = nil
        await load()
        return true
    }
}
