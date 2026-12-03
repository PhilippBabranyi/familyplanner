import Foundation

/// The bell: open suggestions from the mails, and the decision on each of them.
@MainActor
final class InboxViewModel: ObservableObject {
    @Published private(set) var suggestions: [InboxSuggestion] = []
    @Published private(set) var errorMessage: String?

    private let source: FamilyDataSource
    private let badge: BadgeSetting?

    /// `badge` is where the number of open suggestions is shown on the app icon (nil: nowhere, e.g. previews).
    init(source: FamilyDataSource, badge: BadgeSetting? = nil) {
        self.source = source
        self.badge = badge
    }

    /// Number shown on the bell and on the app icon.
    var count: Int { suggestions.count }

    private func showBadge() async {
        guard let badge else { return }
        await PushBadge.show(count, using: badge)
    }

    func load() async {
        do {
            suggestions = try await source.loadSuggestions()
            errorMessage = nil
            await showBadge()
        } catch {
            // A request that was cancelled (the view went away, a newer load started) is not an error.
            if isCancellation(error) { return }
            errorMessage = "Vorschläge konnten nicht geladen werden."
        }
    }

    /// Removes the suggestion right away and brings it back if saving the decision fails.
    func decide(_ id: String, _ decision: SuggestionDecision) async {
        let previous = suggestions
        suggestions.removeAll { $0.id == id }
        do {
            try await source.decideSuggestion(id: id, decision: decision)
            errorMessage = nil
            await showBadge()
        } catch {
            suggestions = previous
            errorMessage = "Die Entscheidung konnte nicht gespeichert werden."
        }
    }

    /// Hands the push address of this phone to the backend. Failing is not shown: the app works without push.
    func registerDevice(token: String) async {
        do {
            try await source.registerDevice(token: token)
            PushState.registeredAt = Date()
        } catch {
            PushState.registeredAt = nil
        }
    }
}
