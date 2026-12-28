import Foundation

/// The way to school or back that nobody has taken over yet: Home asks for it, with a button per person.
struct HomeQuestion: Identifiable, Equatable {
    enum Way: String {
        case dropoff, pickup
    }

    let way: Way
    let time: TimeOfDay
    var child: PickupChild?
    /// What to take along, nil for nothing.
    var bring: String?

    var id: String { "\(way.rawValue)-\(child?.id ?? "")" }

    /// "Wer holt Kim um 15:20 ab?"
    var text: String {
        let name = child.map { "\($0.name) " } ?? ""
        switch way {
        case .dropoff: return "Wer bringt \(name)um \(time) weg?"
        case .pickup: return "Wer holt \(name)um \(time) ab?"
        }
    }

    /// What a button means, for VoiceOver: "Alex holt ab".
    func answer(by name: String) -> String {
        way == .dropoff ? "\(name) bringt weg" : "\(name) holt ab"
    }
}

/// One line of Home: something that is still ahead today.
struct HomeEntry: Identifiable, Equatable {
    enum Kind: Equatable {
        /// An appointment, with the id of the stored item.
        case appointment(String)
        case task(String)
        /// A drop-off or a pickup that somebody has taken over.
        case way
    }

    let id: String
    let kind: Kind
    /// Nil for a task without a time of day.
    var time: TimeOfDay?
    let title: String
    var detail: String?
    var person: String?
}

/// What is still ahead today, as Home shows it: what has to be decided, and the next entries.
struct HomeDay: Equatable {
    /// More would cover the flower. The seed "Woche" says how many there are and leads to all of them.
    static let maxEntries = 3

    /// The earliest question comes first; Home asks one at a time.
    var questions: [HomeQuestion] = []
    /// Everything ahead: first what has a time, then the tasks without one.
    var entries: [HomeEntry] = []
    /// True if there was something today that is over or done by now.
    var hasFinishedSomething = false

    /// How much of today is still ahead, open questions included.
    var count: Int { questions.count + entries.count }

    /// What the card says when nothing is ahead, nil otherwise.
    var emptyText: String? {
        guard count == 0 else { return nil }
        return hasFinishedSomething ? EmptyTexts.homeAllDone : EmptyTexts.homeNothing
    }

    /// The lines that Home shows.
    func next(_ limit: Int = HomeDay.maxEntries) -> [HomeEntry] { Array(entries.prefix(limit)) }
}

extension HomeEntry {
    /// An appointment or a task of the week as a line of Home.
    init(_ item: WeekItem) {
        let isTask = item.taskId != nil
        self.init(
            id: item.id,
            kind: item.taskId.map(Kind.task) ?? .appointment(item.sourceId ?? ""),
            time: item.hasTime ? item.time : nil,
            title: item.title,
            detail: Self.detail(of: item, isTask: isTask),
            person: item.assignee
        )
    }

    /// The second line: until when a task is due, the cash, the place, the note. Nil if there is nothing to say.
    private static func detail(of item: WeekItem, isTask: Bool) -> String? {
        var parts: [String] = []
        // The circle takes the place of the time, so a task says it here.
        if isTask, item.hasTime { parts.append("bis \(item.time) Uhr") }
        if case let .cash(cents)? = item.tag, cents > 0 {
            parts.append(formattedEuros(cents: cents) + (item.cashReady ? " liegen bereit" : " bereitlegen"))
        }
        if let place = item.place { parts.append(place) }
        if let note = item.note { parts.append(note) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
