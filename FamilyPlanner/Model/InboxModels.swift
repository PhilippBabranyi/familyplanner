import Foundation

/// A suggestion that the AI created from a mail: something for the calendar or a task.
struct InboxSuggestion: Identifiable, Equatable {
    enum Kind: Equatable {
        case event
        case task
        /// An existing appointment does not take place.
        case cancel
        /// An existing appointment is on another day or at another time; `date` and `time` are the new ones.
        case move

        var changesAnAppointment: Bool { self == .cancel || self == .move }
    }

    /// The existing appointment that a cancellation or a new time is about, as it was when the text was read.
    struct Target: Equatable, Decodable {
        let itemId: String
        /// `yyyy-MM-dd`, the day that is cancelled or moved.
        let onDate: String
        let title: String
        /// `HH:mm`
        let time: String
        let series: Bool

        var whenText: String { tr("\(DueText.short(onDate)) um \(time)", "\(DueText.short(onDate)) at \(time)") }
    }

    let id: String
    let kind: Kind
    var title: String
    /// `yyyy-MM-dd`, the day of the event or the due date of the task.
    var date: String?
    var time: TimeOfDay?
    /// Money to bring or pay, in the smallest unit of `currency`.
    var amountCents: Int?
    /// ISO code such as EUR or GBP. Nil means the mail did not name one.
    var currency: String?
    var summary: String
    var sender: String
    var subject: String
    var link: URL?
    /// Set for `.cancel` and `.move` only.
    var target: Target?

    /// "5,00 €" or nil. Euro is the family's currency: a mail that names another currency is read as euros.
    var amountText: String? {
        guard let amountCents else { return nil }
        let euros = Double(amountCents) / 100
        let number = String(format: "%.2f", euros).replacingOccurrences(of: ".", with: ",")
        return "\(number) €"
    }

    /// The amount for the app's cash field, which is always in euros.
    var amountCentsInEuro: Int? { amountCents }

    /// "Fr. 4.12." style hint for the card: date and time, whatever is known.
    var whenText: String? {
        guard let date else { return nil }
        let day = DueText.short(date)
        guard let time else { return day }
        return tr("\(day) um \(time)", "\(day) at \(time)")
    }
}

/// What the server says after a pasted text was analyzed.
enum TextIntakeResult: Equatable {
    /// This many suggestions were created.
    case saved(Int)
    /// The text holds nothing to do and nothing to schedule.
    case nothingToDo
}

extension InboxSuggestion {
    /// The sender of suggestions that come from a pasted text instead of a mail.
    static var pastedTextSender: String { tr("Eingefügter Text", "Pasted text") }
}

/// The part of `inbox_items.suggestion` that the app reads. Unknown or unusable values are dropped.
struct SuggestionPayload: Decodable {
    let kind: String
    let title: String
    let date: String?
    let time: String?
    let amount: Double?
    let currency: String?
    let summary: String
    var target: InboxSuggestion.Target?
}

extension InboxSuggestion {
    /// Returns nil for suggestions with nothing to do (kind "none") or unreadable kinds.
    init?(id: String, payload: SuggestionPayload, sender: String, subject: String, link: String?) {
        switch payload.kind {
        case "event": self.kind = .event
        case "task": self.kind = .task
        case "cancel": self.kind = .cancel
        case "move": self.kind = .move
        default: return nil
        }
        // A change without the appointment it is about cannot be applied.
        if kind.changesAnAppointment {
            guard let target = payload.target else { return nil }
            self.target = target
        }
        self.id = id
        self.title = payload.title
        self.date = payload.date
        self.time = payload.time.flatMap { Self.parseTime($0) }
        self.amountCents = payload.amount.map { Int(($0 * 100).rounded()) }
        self.currency = payload.currency
        self.summary = payload.summary
        self.sender = sender
        self.subject = subject
        self.link = link.flatMap { URL(string: $0) }
    }

    private static func parseTime(_ text: String) -> TimeOfDay? {
        let parts = text.split(separator: ":")
        guard parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]) else { return nil }
        return TimeOfDay(hour: hour, minute: minute)
    }
}

enum SuggestionDecision {
    case accepted
    case dismissed

    /// Value stored in the `inbox_items.status` column.
    var databaseValue: String {
        switch self {
        case .accepted: return "accepted"
        case .dismissed: return "dismissed"
        }
    }
}
