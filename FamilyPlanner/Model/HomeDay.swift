import Foundation

/// The way to school or back that nobody has taken over yet: Home asks for it, with a button per person.
struct HomeQuestion: Identifiable, Equatable {
    let way: DayWay
    let time: TimeOfDay
    /// What to take along, nil for nothing.
    var bring: String?

    var id: String { way.id }

    /// "Wer holt Kim um 15:20 ab?"
    var text: String {
        let name = way.child.map { "\($0.name) " } ?? ""
        switch way.direction {
        case .dropoff: return "Wer bringt \(name)um \(time) weg?"
        case .pickup: return "Wer holt \(name)um \(time) ab?"
        }
    }
}

/// What is still ahead today, as Home shows it: what has to be decided, and the next entries.
struct HomeDay: Equatable {
    /// More would cover the flower. The seed "Woche" says how many there are and leads to all of them.
    static let maxEntries = 3

    /// The earliest question comes first; Home asks one at a time.
    var questions: [HomeQuestion] = []
    /// Everything ahead: first what has a time, then the tasks without one.
    var entries: [DayEntry] = []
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
    func next(_ limit: Int = HomeDay.maxEntries) -> [DayEntry] { Array(entries.prefix(limit)) }
}

extension HomeDay {
    /// Today as Home shows it, made of all entries of the day.
    init(_ all: [DayEntry]) {
        for entry in all {
            if entry.isOver || entry.isDone { hasFinishedSomething = true }
            guard entry.isAhead else { continue }
            if entry.isOpen, case let .way(way) = entry.kind, let time = entry.time {
                questions.append(HomeQuestion(way: way, time: time, bring: entry.detail))
            } else {
                entries.append(entry)
            }
        }
    }
}
