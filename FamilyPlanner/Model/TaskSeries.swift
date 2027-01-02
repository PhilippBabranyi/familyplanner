import Foundation

/// How often a recurring task comes back.
enum Rhythm: String, CaseIterable, Identifiable {
    case daily
    case weekly
    case monthly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .daily: return tr("Täglich", "Daily")
        case .weekly: return tr("Wöchentlich", "Weekly")
        case .monthly: return tr("Monatlich", "Monthly")
        }
    }
}

/// A recurring task: the rhythm plus what each task of it looks like. A nil id creates a new series.
/// The database creates the real tasks of a series 8 weeks ahead.
struct TaskSeriesDraft: Equatable, Identifiable {
    var id: String?
    var title: String
    var assigneeId: String?
    /// `HH:mm` or nil.
    var dueTime: String?
    var cashCents: Int?
    var rhythm: Rhythm
    /// Used for the weekly rhythm.
    var weekdays: Set<Weekday>
    /// 1 to 31, used for the monthly rhythm. In a shorter month the last day of the month counts.
    var dayOfMonth: Int?
    /// First day, `yyyy-MM-dd`.
    var startsOn: String
    /// Last day, `yyyy-MM-dd`, or nil for no end.
    var repeatUntil: String?

    /// The database refuses a series that cannot produce a task, so the form checks the same things.
    var isValid: Bool {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        if let repeatUntil, repeatUntil < startsOn { return false }
        switch rhythm {
        case .daily: return true
        case .weekly: return !weekdays.isEmpty
        case .monthly: return (1...31).contains(dayOfMonth ?? 0)
        }
    }

    /// A short description for the form, e.g. "Jeden Mo und Do".
    var summary: String {
        switch rhythm {
        case .daily:
            return "Jeden Tag"
        case .weekly:
            let names = weekdays.sorted { $0.rawValue < $1.rawValue }.map(\.shortName)
            guard let last = names.last else { return "Wochentage wählen" }
            if names.count == 1 { return "Jeden \(last)" }
            return "Jeden " + names.dropLast().joined(separator: ", ") + " und " + last
        case .monthly:
            guard let day = dayOfMonth else { return "Tag wählen" }
            return "Jeden Monat am \(day)."
        }
    }
}
