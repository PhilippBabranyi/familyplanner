import Foundation

enum TaskStatus: CaseIterable {
    case open
    case doing
    case done

    /// The status a task moves to when its button is tapped. Done tasks can be reopened.
    var next: TaskStatus {
        switch self {
        case .open: return .doing
        case .doing: return .done
        case .done: return .open
        }
    }

    var title: String {
        switch self {
        case .open: return "Offen"
        case .doing: return tr("Läuft", "Doing")
        case .done: return "Fertig"
        }
    }

    var actionTitle: String {
        switch self {
        case .open: return "Starten"
        case .doing: return "Erledigt"
        case .done: return tr("Wieder öffnen", "Reopen")
        }
    }
}

struct TaskItem: Identifiable {
    let id: String
    var title: String
    /// Display name of the person the task is assigned to, nil if unassigned.
    var assignee: String?
    var assigneeId: String?
    /// Due date as `yyyy-MM-dd`, nil if there is none.
    var dueOn: String?
    /// Time of day of the deadline, `HH:mm`, only together with a date.
    var dueTime: String?
    /// Human-readable due date, e.g. "bis 28.11." or "ohne Datum".
    var due: String
    var status: TaskStatus
    /// Cash needed for the task in cents, e.g. money to bring to school.
    var cashCents: Int?
    /// The mail this task was created from, if any.
    var source: MailSource?
    /// The recurring task this one belongs to, if any.
    var seriesId: String?
    /// Minutes before `dueTime` at which the assigned person's phone rings an alarm. Nil: no alarm.
    var alarmMinutes: Int?
    /// When the task was finished, nil while it is not done.
    var doneAt: Date?
    /// True once the task was archived by hand.
    var archived = false
    /// A free note ("bring the form"); empty for none.
    var note = ""

    /// The task as a new entry, to put it back after it was deleted by mistake.
    var restoreDraft: TaskDraft {
        TaskDraft(
            id: nil, title: title, assigneeId: assigneeId, dueOn: dueOn, cashCents: cashCents, dueTime: dueTime,
            alarmMinutes: alarmMinutes, source: source, note: note
        )
    }
}

/// Where a task is shown: "Neu" (nobody has it yet), "Läuft" (somebody has it) or "Fertig". As soon as a person is
/// chosen the task runs, so there is no separate "start".
enum TaskLane {
    case new
    case running
    case done
}

extension TaskItem {
    var lane: TaskLane {
        if status == .done { return .done }
        return assignee == nil ? .new : .running
    }
}

/// The running tasks of one person.
struct PersonLane: Identifiable {
    let name: String
    let tasks: [TaskItem]
    var id: String { name }
}

/// Narrows the task list to one person, or to tasks nobody is responsible for.
enum TaskFilter: Hashable {
    case everyone
    case person(String)
    case nobody

    var title: String {
        switch self {
        case .everyone: return tr("Alle", "All")
        case .person(let name): return name
        case .nobody: return tr("Niemand", "Nobody")
        }
    }

    func matches(_ task: TaskItem) -> Bool {
        switch self {
        case .everyone: return true
        case .person(let name): return task.assignee == name
        case .nobody: return task.assignee == nil
        }
    }
}

struct TaskBoard {
    var tasks: [TaskItem]
    /// Tasks of a recurring series that are due after this day (`yyyy-MM-dd`) are not listed, so that the list
    /// shows the coming week of a series and not all of the weeks that are already prepared. Nil lists everything.
    var shownUntil: String?
    /// Done tasks finished before this moment count as archived. Nil archives only by hand.
    var archiveCutoff: Date?

    /// Finished tasks leave the lists after this many days.
    static let autoArchiveDays = 7

    /// The moment before which a task finished on its own counts as archived, seen from `now`.
    static func cutoff(from now: Date) -> Date {
        now.addingTimeInterval(-Double(autoArchiveDays) * 86_400)
    }

    func isArchived(_ task: TaskItem) -> Bool {
        guard task.status == .done else { return false }
        if task.archived { return true }
        guard let cutoff = archiveCutoff, let doneAt = task.doneAt else { return false }
        return doneAt < cutoff
    }

    /// Finished tasks that are out of the lists, the most recently finished first.
    var archivedTasks: [TaskItem] {
        tasks.filter(isArchived).sorted { ($0.doneAt ?? .distantPast) > ($1.doneAt ?? .distantPast) }
    }

    /// Tasks in one status. Tasks nobody is responsible for come first, because they need an owner.
    func tasks(in status: TaskStatus, matching filter: TaskFilter = .everyone) -> [TaskItem] {
        let listed = tasks.filter { $0.status == status && isListed($0) && !isArchived($0) && filter.matches($0) }
        return listed.filter { $0.assignee == nil } + listed.filter { $0.assignee != nil }
    }

    /// The filters worth offering: everyone, each person who has a listed task, and "nobody" if such a task exists.
    var filters: [TaskFilter] {
        let listed = tasks.filter { isListed($0) && !isArchived($0) }
        let names = Set(listed.compactMap(\.assignee)).sorted()
        let nobody: [TaskFilter] = listed.contains { $0.assignee == nil } ? [.nobody] : []
        return [.everyone] + names.map(TaskFilter.person) + nobody
    }

    private func isListed(_ task: TaskItem) -> Bool {
        guard let limit = shownUntil, task.seriesId != nil, let due = task.dueOn else { return true }
        return due <= limit
    }

    func count(in status: TaskStatus, matching filter: TaskFilter = .everyone) -> Int {
        tasks(in: status, matching: filter).count
    }

    /// Tasks nobody has yet, what is due first at the top.
    var newTasks: [TaskItem] {
        tasks.filter { $0.lane == .new && isListed($0) }.sortedByDue()
    }

    /// The running tasks by person, what is late or due first at the top. The list of `me` comes first, the others
    /// follow by name.
    func runningLanes(me signedIn: String?) -> [PersonLane] {
        let running = tasks.filter { $0.lane == .running && isListed($0) }.sortedByDue()
        let names = Set(running.compactMap(\.assignee))
        let first = signedIn.flatMap { names.contains($0) ? $0 : nil }
        let ordered = (first.map { [$0] } ?? []) + names.filter { $0 != first }.sorted()
        return ordered.map { name in PersonLane(name: name, tasks: running.filter { $0.assignee == name }) }
    }

    /// Finishes a task. Unknown ids are ignored.
    mutating func complete(_ id: String, at now: Date = Date()) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[index].status = .done
        tasks[index].archived = false
        tasks[index].doneAt = now
    }

    /// Archives every finished task that is not archived yet.
    mutating func archiveDone() {
        for index in tasks.indices where tasks[index].status == .done {
            tasks[index].archived = true
        }
    }

    /// Moves a task to its next status. Unknown ids are ignored.
    mutating func advance(_ id: String, at now: Date = Date()) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[index].status = tasks[index].status.next
        tasks[index].archived = false
        tasks[index].doneAt = tasks[index].status == .done ? now : nil
    }
}
