import Foundation

/// Until when a task is due, said the way one would: "heute", "bis Freitag", "überfällig seit gestern".
struct TaskDue: Equatable {
    let text: String
    let isOverdue: Bool

    /// `today` as `yyyy-MM-dd`. Without a date the task's own words stay ("ohne Datum").
    init(_ task: TaskItem, today: String) {
        guard let dueOn = task.dueOn, let days = Self.days(from: today, to: dueOn) else {
            text = task.due
            isOverdue = false
            return
        }
        let clock = task.dueTime.map { tr("\($0) Uhr", $0) }
        let until = { (value: String) in tr("bis \(value)", "until \(value)") }
        isOverdue = days < 0
        switch days {
        case ..<(-6):
            text = tr("überfällig seit \(DueText.short(dueOn))", "overdue since \(DueText.short(dueOn))")
        case -1:
            text = tr("überfällig seit gestern", "overdue since yesterday")
        case ..<0:
            text = tr("überfällig seit \(Self.weekday(of: dueOn))", "overdue since \(Self.weekday(of: dueOn))")
        case 0:
            text = [tr("heute", "today"), clock.map(until)].compactMap { $0 }.joined(separator: " ")
        case 1:
            text = [tr("morgen", "tomorrow"), clock.map(until)].compactMap { $0 }.joined(separator: " ")
        case 2...6:
            text = [until(Self.weekday(of: dueOn)), clock].compactMap { $0 }.joined(separator: ", ")
        default:
            text = [DueText.make(from: dueOn), clock].compactMap { $0 }.joined(separator: ", ")
        }
    }

    private static func days(from one: String, to other: String) -> Int? {
        let calendar = WeekBuilder.calendar()
        guard let start = WeekBuilder.date(fromISO: one, calendar: calendar),
              let end = WeekBuilder.date(fromISO: other, calendar: calendar) else { return nil }
        return calendar.dateComponents([.day], from: start, to: end).day
    }

    private static func weekday(of day: String) -> String {
        let calendar = WeekBuilder.calendar()
        guard let date = WeekBuilder.date(fromISO: day, calendar: calendar) else { return day }
        return WeekBuilder.weekday(of: date, calendar: calendar).longName
    }
}

extension Sequence where Element == TaskItem {
    /// What is late or due first is at the top, what has no date at the end. Within a day the ones with a time come
    /// first. Tasks that are equal in that keep their order.
    func sortedByDue() -> [TaskItem] {
        func key(_ task: TaskItem) -> String { "\(task.dueOn ?? "9999-12-31") \(task.dueTime ?? "99:99")" }
        return enumerated().sorted { one, other in
            let (first, second) = (key(one.element), key(other.element))
            return first == second ? one.offset < other.offset : first < second
        }.map(\.element)
    }
}

extension EntryLook {
    /// A task on the page of the tasks, seen from `today` (`yyyy-MM-dd`).
    init(_ task: TaskItem, today: String, showsPerson: Bool = false) {
        let due = TaskDue(task, today: today)
        let cash = task.cashCents.flatMap { $0 > 0 ? formattedEuros(cents: $0) : nil }
        // A finished task is not late anymore, and when it was due does not matter.
        let when = task.status == .done || due.isOverdue ? nil : due.text
        let rest = [when, cash, task.note.nilIfEmpty].compactMap { $0 }
        self.init(
            title: task.title, detail: rest.joined(separator: " · ").nilIfEmpty, person: task.assignee,
            alert: due.isOverdue && task.status != .done ? due.text : nil,
            showsPerson: showsPerson && task.assignee != nil, ringsAlarm: task.ringsAlarm,
            isTicked: task.status == .done, wraps: true
        )
    }
}

/// Who can take a new task with one tap. More than three people do not fit beside the name of the task: then the two
/// first ones with a phone have a button of their own, and everyone else is behind "…".
struct TaskPeople: Equatable {
    let buttons: [Member]
    let others: [Member]

    init(_ members: [Member]) {
        let withPhone = members.filter { Member.personId(from: $0.id) == nil }
        let ordered = withPhone + members.filter { Member.personId(from: $0.id) != nil }
        guard ordered.count > 3 else {
            buttons = ordered
            others = []
            return
        }
        buttons = Array(ordered.prefix(2))
        others = Array(ordered.dropFirst(2))
    }
}
