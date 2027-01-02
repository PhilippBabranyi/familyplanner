import Foundation

/// How the phone hands its push address (and the language of its pushes) to the backend.
enum DeviceRegistration {
    /// True if the backend says the function is not there: the SQL step that adds the language has not been run yet.
    static func isMissingFunction(_ error: Error) -> Bool {
        let text = String(describing: error)
        return ["PGRST202", "42883", "Could not find the function"].contains(where: text.contains)
    }

    /// Registers with the language. If the backend does not know that version of the function yet (SQL step not run),
    /// the address is registered without it, so that push works whatever the order of SQL step and app build.
    static func register(
        token: String,
        language: String,
        withLanguage: (String, String) async throws -> Void,
        withoutLanguage: (String) async throws -> Void
    ) async throws {
        do {
            try await withLanguage(token, language)
        } catch {
            guard isMissingFunction(error) else { throw error }
            try await withoutLanguage(token)
        }
    }
}

/// Tells the backend about a language switch once: it waits until the person has stopped switching, and sends nothing
/// if the language that counts is the one the backend already has. Switching back and forth quickly sends at most
/// the last choice, so the answers of the backend cannot arrive in the wrong order.
@MainActor
final class LanguageSync {
    private let delayNanoseconds: UInt64
    private var pending: Task<Void, Never>?
    private var lastSent: (token: String, language: AppLanguage)?

    init(delayNanoseconds: UInt64 = 2_000_000_000) {
        self.delayNanoseconds = delayNanoseconds
    }

    /// The backend has this address with this language (after a registration that worked).
    func markSent(token: String, language: AppLanguage) {
        lastSent = (token, language)
    }

    /// `send` returns true if the backend took it; only then the language counts as sent.
    func languageChanged(
        token: String,
        language: AppLanguage,
        send: @escaping (String, AppLanguage) async -> Bool
    ) {
        pending?.cancel()
        pending = nil
        if let lastSent, lastSent.token == token, lastSent.language == language { return }
        let wait = delayNanoseconds
        pending = Task { [weak self] in
            try? await Task.sleep(nanoseconds: wait)
            guard !Task.isCancelled else { return }
            if await send(token, language) { self?.markSent(token: token, language: language) }
        }
    }
}
