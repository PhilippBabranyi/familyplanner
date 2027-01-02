import Foundation

/// The way to school ("Wegbringen") or back ("Abholung") of one child on one day.
struct DayWay: Hashable, Identifiable {
    enum Direction: String {
        case dropoff, pickup
    }

    let direction: Direction
    /// `yyyy-MM-dd`
    let day: String
    var child: PickupChild?

    var id: String { "\(direction.rawValue)-\(child?.id ?? "")-\(day)" }

    /// "Abholung Kim"
    var title: String { direction == .pickup ? child?.label ?? tr("Abholung", "Pickup") : DropoffPlan.label(of: child) }

    /// What the week asks while nobody takes it.
    var question: String {
        direction == .pickup ? tr("Wer holt ab?", "Who picks up?") : tr("Wer bringt weg?", "Who drops off?")
    }

    /// What a button with a name means, for VoiceOver: "Alex holt ab".
    func answer(by name: String) -> String { direction == .pickup ? "\(name) holt ab" : "\(name) bringt weg" }
}

/// One line of a day, the same on Home and in the week: an appointment, a task, or a way to school or back.
struct DayEntry: Identifiable, Equatable {
    enum Kind: Equatable {
        /// An appointment, with the id of the stored item.
        case appointment(String)
        case task(String)
        case way(DayWay)
    }

    let id: String
    let kind: Kind
    /// Nil for a task without a time of day.
    var time: TimeOfDay?
    let title: String
    var detail: String?
    var person: String?
    /// Where it takes place, for the weather there.
    var place: String?
    var ringsAlarm = false
    /// Its time has passed. A task is never over, only done.
    var isOver = false
    var isDone = false
    /// Does not take place on this day. It stays in the week, crossed out, so that this can be taken back.
    var isCancelled = false
    /// A way that nobody has taken over yet, although it is still ahead.
    var isOpen = false

    /// True while there is still something to do or to go to.
    var isAhead: Bool { !isOver && !isDone && !isCancelled }

    var isTask: Bool {
        if case .task = kind { return true }
        return false
    }

    /// What the UI tests find the line by.
    var identifier: String {
        switch kind {
        case let .appointment(id), let .task(id): return id
        case let .way(way): return way.id
        }
    }

    /// By time. What has no time comes last; entries at the same time keep their order.
    static func sorted(_ entries: [DayEntry]) -> [DayEntry] {
        entries.enumerated().sorted { one, other in
            switch (one.element.time, other.element.time) {
            case let (first?, second?) where first != second: return first < second
            case (_?, nil): return true
            case (nil, _?): return false
            default: return one.offset < other.offset
            }
        }.map(\.element)
    }
}

extension DayEntry {
    /// An appointment or a task of the week.
    init(_ item: WeekItem, isOver: Bool = false) {
        self.init(
            id: item.id,
            kind: item.taskId.map(Kind.task) ?? .appointment(item.sourceId ?? ""),
            time: item.hasTime ? item.time : nil,
            title: item.title,
            detail: Self.detail(of: item),
            person: item.assignee,
            place: item.place,
            ringsAlarm: item.ringsAlarm && !item.cancelled,
            isOver: isOver,
            isDone: item.isDone,
            isCancelled: item.cancelled
        )
    }

    /// The second line: until when a task is due, the cash, the place, the note. Nil if there is nothing to say.
    private static func detail(of item: WeekItem) -> String? {
        var parts: [String] = []
        if item.cancelled { parts.append(EntryWords.cancelled) }
        // The circle takes the place of the time, so a task says it here.
        if item.taskId != nil, item.hasTime { parts.append(tr("bis \(item.time) Uhr", "by \(item.time)")) }
        if case let .cash(cents)? = item.tag, cents > 0, !item.cancelled {
            let euros = formattedEuros(cents: cents)
            parts.append(item.cashReady
                ? tr("\(euros) liegen bereit", "\(euros) ready")
                : tr("\(euros) bereitlegen", "\(euros) to set aside"))
        }
        if let place = item.place { parts.append(place) }
        if let note = item.note { parts.append(note) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// The words for an entry that does not take place on a day, the same in the swipe, the menu and the line.
enum EntryWords {
    static var cancelled: String { tr("Fällt aus", "Cancelled") }
    static var takesPlace: String { tr("Findet statt", "Takes place") }
}

/// Formats cents as euros, e.g. 4000 -> "40 €".
func formattedEuros(cents: Int) -> String {
    cents % 100 == 0 ? "\(cents / 100) €" : String(format: "%.2f €", Double(cents) / 100)
}
