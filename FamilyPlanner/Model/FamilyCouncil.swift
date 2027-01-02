import Foundation

/// "Familienrat": what waits for a decision, on one page for ten minutes together (Sunday evening, say). Everything
/// is read from what the app knows already; nothing is stored and nobody is compared with anybody.
struct FamilyCouncil: Equatable {
    struct LateTask: Equatable, Identifiable {
        let id: String
        let title: String
        /// "überfällig seit gestern"
        let since: String
        /// Who has it, nil if nobody.
        let person: String?
    }

    /// Mail suggestions waiting in the bell.
    var suggestions = 0
    /// Tasks nobody is responsible for yet ("Wer macht das?").
    var unassigned = 0
    var late: [LateTask] = []
    /// Ways to school or back that nobody has taken over, as "Mo 4.1.: Abholung Kim 15:20".
    var openWays: [String] = []
    /// Occasions of the coming days, as "Anna Test: In 3 Tagen Geburtstag".
    var occasions: [String] = []

    /// Late tasks that are named; more are only counted.
    static let shownLate = 5
    /// The days that the look at the week covers.
    static let weekDays = 7

    /// True if nothing waits: then the page says so and thanks.
    var isEmpty: Bool { suggestions == 0 && unassigned == 0 && late.isEmpty && openWays.isEmpty }

    /// How many late tasks are not named.
    var moreLate: Int { max(0, late.count - Self.shownLate) }

    /// What waits for an answer, in one line: "2 Vorschläge, 3 Aufgaben ohne Zuständigen". Nil if nothing.
    var decisionsText: String? {
        var parts: [String] = []
        if suggestions > 0 {
            parts.append(suggestions == 1
                ? tr("1 Vorschlag in der Glocke", "1 suggestion in the bell")
                : tr("\(suggestions) Vorschläge in der Glocke", "\(suggestions) suggestions in the bell"))
        }
        if unassigned > 0 {
            parts.append(unassigned == 1
                ? tr("1 Aufgabe ohne Zuständigen", "1 task without an owner")
                : tr("\(unassigned) Aufgaben ohne Zuständigen", "\(unassigned) tasks without an owner"))
        }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    /// What the council reads besides the tasks.
    struct Sources {
        var suggestions = 0
        var openWays: [String] = []
        var occasions: [Occasion] = []
    }

    static func make(_ sources: Sources, board: TaskBoard, today: String, now: Date) -> FamilyCouncil {
        let running = board.tasks(in: .open) + board.tasks(in: .doing)
        let late = running.filter { TaskDue($0, today: today).isOverdue }.sortedByDue().map {
            LateTask(id: $0.id, title: $0.title, since: TaskDue($0, today: today).text, person: $0.assignee)
        }
        let ahead = OccasionPlan.sorted(sources.occasions, from: now).filter {
            ($0.daysUntil(from: now) ?? Int.max) < weekDays
        }
        let near = ahead.map {
            "\($0.name): \($0.dayText(from: now))"
        }
        return FamilyCouncil(
            suggestions: sources.suggestions,
            unassigned: board.tasks(in: .open).filter { $0.assignee == nil }.count,
            late: late,
            openWays: sources.openWays,
            occasions: near
        )
    }
}
