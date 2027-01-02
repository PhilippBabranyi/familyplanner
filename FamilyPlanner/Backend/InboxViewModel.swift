import Foundation

/// The bell: open suggestions from the mails, and the decision on each of them.
@MainActor
final class InboxViewModel: ObservableObject {
    @Published private(set) var suggestions: [InboxSuggestion] = []
    @Published private(set) var errorMessage: String?
    /// Why the last "suggest from copied text" gave nothing, in words for the person.
    @Published private(set) var pasteMessage: String?
    /// What the AI made of the last text; nil if it could not be asked (or nothing was asked yet).
    private(set) var lastTextResult: TextIntakeResult?
    @Published private(set) var isReadingText = false

    /// The server refuses longer texts; one message is far shorter.
    static let maxTextCharacters = 4000

    private let source: FamilyDataSource
    private let badge: BadgeSetting?
    private let languageSync: LanguageSync

    /// `badge` is where the number of open suggestions is shown on the app icon (nil: nowhere, e.g. previews).
    /// `languageDelayNanoseconds` is how long a language switch waits before the backend is told (tests make it short).
    init(source: FamilyDataSource, badge: BadgeSetting? = nil, languageDelayNanoseconds: UInt64 = 2_000_000_000) {
        self.source = source
        self.badge = badge
        self.languageSync = LanguageSync(delayNanoseconds: languageDelayNanoseconds)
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
            errorMessage = MissingMigration.message(tr(
                "Vorschläge konnten nicht geladen werden.",
                "The suggestions could not be loaded."
            ), error: error)
        }
    }

    /// A new try begins without the message of the last one.
    func clearMessage() { pasteMessage = nil }

    /// Sends a copied text (for example a WhatsApp message) to be read and shows the suggestion that comes back.
    /// True if the text was dealt with (it gave suggestions, had nothing to do, or cannot be sent at all), false if
    /// the server could not be reached and a later try makes sense.
    @discardableResult
    func suggest(fromText text: String?) async -> Bool {
        pasteMessage = nil
        lastTextResult = nil
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !trimmed.isEmpty else {
            pasteMessage = tr("Die Zwischenablage ist leer. Kopiere zuerst eine Nachricht, zum Beispiel in WhatsApp.",
                              "The clipboard is empty. Copy a message first, for example in WhatsApp.")
            return true
        }
        guard trimmed.count <= Self.maxTextCharacters else {
            pasteMessage = tr("Der Text ist zu lang (mehr als \(Self.maxTextCharacters) Zeichen). "
                              + "Kopiere nur die eine Nachricht.",
                              "The text is too long (more than \(Self.maxTextCharacters) characters). "
                                + "Copy just the one message.")
            return true
        }
        isReadingText = true
        defer { isReadingText = false }
        do {
            let result = try await source.submitText(trimmed)
            lastTextResult = result
            switch result {
            case .saved: await load()
            case .nothingToDo: pasteMessage = tr(
                "In dem Text steht keine Aufgabe und kein Termin.",
                "There's no task and no appointment in the text."
            )
            }
            return true
        } catch {
            pasteMessage = tr(
                "Das hat nicht geklappt. Bitte gleich noch einmal versuchen.",
                "That didn't work. Please try again in a moment."
            )
            return false
        }
    }

    /// Reads what was shared with the app from other apps (photos, texts) and shows the suggestions. An item is
    /// forgotten once it was dealt with; if the server cannot be reached it stays for the next time.
    func processShared(_ box: ShareInbox = .shared) async {
        for item in box.items() {
            let handled: Bool
            switch item.content {
            case let .text(text): handled = await suggest(fromText: text)
            case let .photo(data): handled = await suggest(fromPhoto: data)
            }
            guard handled else { return }
            box.remove(item)
        }
    }

    /// The model for the "Rezept" button: it reads a recipe photo and fills a shopping list.
    func makeRecipeModel() -> RecipeViewModel { RecipeViewModel(source: source) }

    /// Sends a photo of a document (invitation, letter, invoice) to be read and shows the suggestions that come back.
    /// True if the photo was dealt with, false if the server could not be reached.
    @discardableResult
    func suggest(fromPhoto jpeg: Data?) async -> Bool {
        pasteMessage = nil
        guard let jpeg, !jpeg.isEmpty else {
            pasteMessage = tr(
                "Das Foto konnte nicht gelesen werden. Bitte ein anderes versuchen.",
                "The photo could not be read. Please try another one."
            )
            return true
        }
        isReadingText = true
        defer { isReadingText = false }
        do {
            switch try await source.submitPhoto(jpeg) {
            case .saved: await load()
            case .nothingToDo: pasteMessage = tr(
                "Auf dem Foto steht keine Aufgabe und kein Termin.",
                "There's no task and no appointment in the photo."
            )
            }
            return true
        } catch {
            pasteMessage = tr(
                "Das hat nicht geklappt. Bitte gleich noch einmal versuchen.",
                "That didn't work. Please try again in a moment."
            )
            return false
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
            errorMessage = tr("Die Entscheidung konnte nicht gespeichert werden.", "The decision could not be saved.")
        }
    }

    /// Hands the push address of this phone and its language to the backend. Failing is not shown: the app works
    /// without push. The address is kept, so that switching the language can tell the backend again.
    /// Returns true if the backend took it.
    @discardableResult
    func registerDevice(token: String, language: AppLanguage = LanguageManager.shared.language) async -> Bool {
        PushState.lastToken = token
        do {
            try await source.registerDevice(token: token, language: language.rawValue)
            PushState.registeredAt = Date()
            languageSync.markSent(token: token, language: language)
            return true
        } catch {
            PushState.registeredAt = nil
            return false
        }
    }

    /// The person switched the language: the backend hears about it once, after a short wait, and only if it is news.
    func languageChanged(_ language: AppLanguage) {
        guard let token = PushState.lastToken else { return }
        languageSync.languageChanged(token: token, language: language) { [weak self] token, language in
            await self?.registerDevice(token: token, language: language) ?? false
        }
    }
}
