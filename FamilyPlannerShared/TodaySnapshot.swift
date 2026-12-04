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
