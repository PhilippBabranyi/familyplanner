import Foundation

/// An open task whose date falls into an absence.
struct AffectedTask: Identifiable, Equatable {
    let id: String
    let title: String
    /// `yyyy-MM-dd`
    let dueOn: String
}

/// What to do with a task that falls into an absence.
enum TaskDecision: Equatable {
    case keep
    /// The task is due on the day after the return instead.
    case moveToReturn
}

extension AbsencePlanner {
    /// The open tasks with a date in the absence that belong to one of the people (all of them, also those
    /// without a person, if the whole family is away). Finished tasks and tasks without a date are left out.
    static func affectedTasks(by draft: AbsenceDraft, in tasks: [TaskItem]) -> [AffectedTask] {
        guard draft.isValid else { return [] }
        let absence = draft.absence
        return tasks.compactMap { task in
            guard task.status != .done, let due = task.dueOn, absence.contains(due) else { return nil }
            let concerned = draft.people.isEmpty || (task.assigneeId != nil && absence.covers(task.assigneeId))
            return concerned ? AffectedTask(id: task.id, title: task.title, dueOn: due) : nil
        }
    }

    /// The day after the last day of the absence, `yyyy-MM-dd`.
    static func returnDay(of draft: AbsenceDraft, calendar: Calendar) -> String? {
        guard let last = WeekBuilder.date(fromISO: draft.endsOn, calendar: calendar),
              let next = calendar.date(byAdding: .day, value: 1, to: last) else { return nil }
        return WeekBuilder.isoString(next, calendar: calendar)
    }

    /// How the absence meets the school holidays: school days (Monday to Friday) that are away outside the
    /// holidays are the days a child is missing at school. Nil if no holidays are entered or no school day is
    /// affected.
    static func holidayHint(for draft: AbsenceDraft, holidays: [Holiday], calendar: Calendar) -> String? {
        guard draft.isValid, !holidays.isEmpty,
              let first = WeekBuilder.date(fromISO: draft.startsOn, calendar: calendar) else { return nil }
        var inside = 0
        var outside = 0
        var names: [String] = []
        for offset in 0..<maxDays {
            guard let date = calendar.date(byAdding: .day, value: offset, to: first) else { break }
            let dayText = WeekBuilder.isoString(date, calendar: calendar)
            if dayText > draft.endsOn { break }
            let weekday = calendar.component(.weekday, from: date)
            guard (2...6).contains(weekday) else { continue }
            if let holiday = holidays.first(where: { $0.contains(dayText) }) {
                inside += 1
                if !names.contains(holiday.name) { names.append(holiday.name) }
            } else {
                outside += 1
            }
        }
        if inside + outside == 0 { return nil }
        if outside == 0 {
            return tr("Liegt in den Ferien (\(names.joined(separator: ", "))).",
                      "Falls in the holidays (\(names.joined(separator: ", "))).")
        }
        let days = outside == 1
            ? tr("1 Schultag fällt", "1 school day falls")
            : tr("\(outside) Schultage fallen", "\(outside) school days fall")
        if inside == 0 {
            return tr("\(days) in die Schulzeit, das Kind fehlt dann in der Schule.",
                      "\(days) in term time, so the child would miss school.")
        }
        return tr("\(days) in die Schulzeit, der Rest liegt in den Ferien (\(names.joined(separator: ", "))).",
                  "\(days) on school days, the rest in the holidays (\(names.joined(separator: ", "))).")
    }
}
