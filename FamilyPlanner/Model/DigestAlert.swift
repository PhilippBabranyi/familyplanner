import Foundation

/// When the server stopped sending the daily hints, the app says so by itself instead of waiting for someone to open
/// the diagnosis page. The limits are looser than on that page, so that one slow run does not cause an alarm.
enum DigestAlert {
    /// The timer calls the function every few minutes: three hours without a run means it is not running.
    static let runStaleAfter: TimeInterval = 3 * 3600
    /// Every day has a morning and an evening hint: two days without any means that something is wrong.
    static let sentStaleAfter: TimeInterval = 48 * 3600
    /// A failure counts while it is this fresh.
    static let errorFreshFor: TimeInterval = 3 * 3600

    /// The sentence to show, or nil if everything is fine or nothing is known (status not readable, never ran).
    static func message(for status: DigestStatus?, now: Date) -> String? {
        guard let status, let lastRun = status.lastRunAt else { return nil }
        if now.timeIntervalSince(lastRun) > runStaleAfter {
            return tr("Die täglichen Hinweise laufen nicht mehr (zuletzt \(since(lastRun, now: now))).",
                      "The daily briefing is no longer running (last \(since(lastRun, now: now))).")
        }
        if let errorAt = status.lastErrorAt, now.timeIntervalSince(errorAt) <= errorFreshFor,
           errorAt >= (status.lastSentAt ?? .distantPast) {
            return tr("Beim Verschicken der Hinweise gab es einen Fehler.",
                      "Sending the briefing ran into an error.")
        }
        if let sent = status.lastSentAt, now.timeIntervalSince(sent) > sentStaleAfter {
            return tr("Seit über zwei Tagen wurde kein Hinweis verschickt.",
                      "No briefing has been sent for over two days.")
        }
        return nil
    }

    private static func since(_ date: Date, now: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = LanguageManager.shared.language.locale
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: now)
    }
}

/// Asks the server how it is doing whenever the app comes to the front.
@MainActor
final class DigestWatch: ObservableObject {
    @Published private(set) var message: String?
    private let source: FamilyDataSource

    init(source: FamilyDataSource) {
        self.source = source
    }

    func check(now: Date = Date()) async {
        // Not readable (no network, SQL missing): nothing is said, the offline banner and the diagnosis cover that.
        guard let status = try? await source.loadDigestStatus() else {
            message = nil
            return
        }
        message = DigestAlert.message(for: status, now: now)
    }
}
