import Foundation

/// What the Apple Watch shows for today. The iPhone builds it and sends it over; the watch only displays it.
/// Plain text on purpose: the watch needs no knowledge of how the planner works.
struct TodaySnapshot: Codable, Equatable {
    struct Entry: Codable, Equatable, Identifiable {
        let id: String
        /// "HH:mm", nil for a task without a time of day.
        let time: String?
        let title: String
        /// Name of the person it is for, nil for everyone.
        let who: String?
        let isTask: Bool
        let isDone: Bool
    }

    /// "Donnerstag, 3. Dezember".
    let dayTitle: String
    /// When the iPhone made this, so the watch can say how old it is.
    let madeAt: Date
    /// The name of the holiday, if today is one. There is no pickup then.
    let holiday: String?
    /// "Pickup Kim 15:20 · Sam", or "Pickup Kim 15:20 · noch niemand eingetragen". Nil: no pickup today.
    let pickup: String?
    let entries: [Entry]
    /// "Bargeld heute: 5,00 €", nil if nothing is needed.
    let cash: String?
}

extension TodaySnapshot {
    /// The key under which the phone puts the snapshot into the data it sends to the watch.
    static let contextKey = "today"

    /// After this long the watch says that the list may be out of date.
    static let staleAfter: TimeInterval = 6 * 60 * 60

    func isStale(at now: Date) -> Bool {
        now.timeIntervalSince(madeAt) > Self.staleAfter
    }

    /// Reads a snapshot from what the phone sent. Anything unreadable gives nil, never a crash.
    static func decode(context: [String: Any]) -> TodaySnapshot? {
        guard let data = context[contextKey] as? Data else { return nil }
        return try? JSONDecoder().decode(TodaySnapshot.self, from: data)
    }
}
