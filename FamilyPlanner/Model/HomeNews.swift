import Foundation

/// The news that the seeds of the dandelion carry: a few words on how much is waiting behind them. Nil means that
/// there is nothing new, and the seed shows its name only.
enum HomeNews {
    /// Occasions are news from two weeks before on: early enough for a present.
    static let occasionDays = 14
    /// A longer name would push the seed off the screen; then only the time is shown.
    static let longestName = 8

    /// "4 heute"
    static func week(_ day: HomeDay) -> String? {
        day.count == 0 ? nil : "\(day.count) \(tr("heute", "today"))"
    }

    /// "4 offen" are the tasks of the signed-in person. Without any, "2 neu" are the ones nobody has yet.
    static func tasks(_ board: TaskBoard, me name: String?) -> String? {
        let mine = board.runningLanes(me: name).first { $0.name == name }?.tasks.count ?? 0
        if mine > 0 { return "\(mine) \(tr("offen", "open"))" }
        let new = board.newTasks.count
        return new > 0 ? "\(new) \(tr("neu", "new"))" : nil
    }

    /// "Oma in 4 Tagen", "2 heute" if there are several on that day.
    static func occasions(_ occasions: [Occasion], today: Date) -> String? {
        guard let first = OccasionPlan.sorted(occasions, from: today).first, let days = first.daysUntil(from: today),
              days <= occasionDays else { return nil }
        let when: String
        switch days {
        case 0: when = tr("heute", "today")
        case 1: when = tr("morgen", "tomorrow")
        default: when = tr("in \(days) Tagen", "in \(days) days")
        }
        let sameDay = occasions.filter { $0.daysUntil(from: today) == days }.count
        if sameDay > 1 { return "\(sameDay) \(when)" }
        let name = first.name.split(whereSeparator: \.isWhitespace).first.map(String.init) ?? ""
        return name.isEmpty || name.count > longestName ? when : "\(name) \(when)"
    }
}

/// The seed of the lists. If something is to be bought it says "Einkauf" and leads right to that list; otherwise it is
/// the seed "Listen" and leads to all of them.
struct HomeListSeed: Equatable {
    var title = Route.lists.title
    var news: String?
    /// The list that opens, nil for the overview.
    var list: CustomList?

    init(lists: [CustomList], openCounts: [String: Int]) {
        let waiting = lists.filter { !$0.isArchived && (openCounts[$0.id] ?? 0) > 0 }
        let shopping = waiting.filter { $0.kind == .shopping }
        let counted = shopping.isEmpty ? waiting : shopping
        let open = counted.reduce(0) { $0 + (openCounts[$1.id] ?? 0) }
        if open > 0 { news = "\(open) \(tr("offen", "open"))" }
        guard !shopping.isEmpty else { return }
        title = CustomListKind.shopping.title
        list = shopping.count == 1 ? shopping.first : nil
    }
}
