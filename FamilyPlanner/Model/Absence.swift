import Foundation

/// A time away: a holiday trip of some people or of the whole family.
struct Absence: Identifiable, Equatable {
    let id: String
    var label: String
    /// First and last day, `yyyy-MM-dd`.
    var startsOn: String
    var endsOn: String
    /// The ids of the people who are away (as `Member.id`). Empty: the whole family.
    var people: Set<String>

    var title: String { label.isEmpty ? tr("Abwesend", "Away") : label }

    func contains(_ dayText: String) -> Bool {
        startsOn <= dayText && dayText <= endsOn
    }

    /// True if this absence concerns the person (always, if it is the whole family).
    func covers(_ memberId: String?) -> Bool {
        if people.isEmpty { return true }
        guard let memberId else { return false }
        return people.contains { $0.caseInsensitiveCompare(memberId) == .orderedSame }
    }
}

/// What the absence form delivers.
struct AbsenceDraft: Equatable {
    /// The absence that is changed; nil for a new one.
    var id: String?
    var label = ""
    var startsOn: String
    var endsOn: String
    var people: Set<String> = []

    var isValid: Bool { startsOn <= endsOn }

    init(id: String? = nil, label: String = "", startsOn: String, endsOn: String, people: Set<String> = []) {
        self.id = id
        self.label = label
        self.startsOn = startsOn
        self.endsOn = endsOn
        self.people = people
    }

    init(_ absence: Absence) {
        self.init(
            id: absence.id, label: absence.label, startsOn: absence.startsOn, endsOn: absence.endsOn,
            people: absence.people
        )
    }

    var absence: Absence {
        Absence(id: id ?? "draft", label: label, startsOn: startsOn, endsOn: endsOn, people: people)
    }
}

/// What to do with an appointment that falls into an absence.
enum AbsenceDecision: Equatable {
    case keep
    case cancel
    case delete
}

/// An occurrence of an appointment that falls into an absence.
struct AffectedAppointment: Identifiable, Equatable {
    /// The id of the week entry: item id and day.
    var id: String { "\(itemId)-\(day)" }
    let itemId: String
    /// `yyyy-MM-dd`
    let day: String
    let title: String
    let time: TimeOfDay
    /// A series cannot be deleted from here, only marked, because deleting would remove every day of it.
    let isSeries: Bool
}

enum AbsencePlanner {
    /// The longest stretch that is searched, so a wrong year cannot freeze the app.
    static let maxDays = 400

    /// The appointments that fall into the absence and belong to one of the people (all of them for the whole
    /// family). Appointments that are already cancelled are left out.
    static func affected(by draft: AbsenceDraft, in data: CalendarData, calendar: Calendar) -> [AffectedAppointment] {
        guard draft.isValid, let first = WeekBuilder.date(fromISO: draft.startsOn, calendar: calendar)
        else { return [] }
        var result: [AffectedAppointment] = []
        let absence = draft.absence
        for offset in 0..<maxDays {
            guard let date = calendar.date(byAdding: .day, value: offset, to: first) else { break }
            let dayText = WeekBuilder.isoString(date, calendar: calendar)
            if dayText > draft.endsOn { break }
            let weekday = WeekBuilder.weekday(of: date, calendar: calendar)
            let inHoliday = data.holidays.contains { $0.contains(dayText) }
            for item in data.items {
                let concerned = draft.people.isEmpty || (item.assigneeId != nil && absence.covers(item.assigneeId))
                guard concerned, WeekBuilder.occurs(item, on: dayText, as: weekday, inHoliday: inHoliday),
                      !data.cancelled.contains("\(item.id)-\(dayText)") else { continue }
                result.append(AffectedAppointment(
                    itemId: item.id, day: dayText, title: item.title, time: item.time, isSeries: item.isSeries
                ))
            }
        }
        return result
    }
}

/// The packing list that is offered when a trip is entered.
enum PackingList {
    /// "Packliste Skiurlaub". Without a name the trip is called "Abwesend", so the list is too.
    static func name(forTrip label: String) -> String {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let what = trimmed.isEmpty ? tr("Abwesend", "Away") : trimmed
        return tr("Packliste \(what)", "Packing list \(what)")
    }
}
