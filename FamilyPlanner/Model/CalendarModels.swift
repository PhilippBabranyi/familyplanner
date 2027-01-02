import Foundation

/// A person who can be picked for a task or an item: a family member with an account, or a person of the
/// household without one (a child). The id of the latter starts with `Member.personPrefix`.
struct Member: Identifiable, Hashable {
    static let personPrefix = "person:"

    let id: String
    let name: String

    /// The database id of a person without an account, nil for family members.
    var personId: String? { Member.personId(from: id) }

    static func personId(from memberId: String?) -> String? {
        guard let memberId, memberId.hasPrefix(personPrefix) else { return nil }
        return String(memberId.dropFirst(personPrefix.count))
    }
}

/// A calendar item as stored in the database, before it is placed in a concrete week.
struct StoredCalendarItem: Identifiable {
    let id: String
    var title: String
    var note: String?
    /// Where the item takes place ("Schwimmbad Essen"); nil or empty: no place. Gives the weather there.
    var place: String?
    /// First (or only) day, `yyyy-MM-dd`.
    var startsOn: String
    var time: TimeOfDay
    /// Weekdays of a series. Empty means a one-off item on `startsOn`.
    var weekdays: Set<Weekday> = []
    /// Last day of a series, `yyyy-MM-dd`. Nil means open end.
    var repeatUntil: String?
    /// If true, the series does not occur on holidays.
    var skipHolidays = false
    var assigneeId: String?
    var assignee: String?
    var cashCents: Int?
    /// Minutes before the time at which the assigned person's phone rings an alarm. Nil: no alarm.
    var alarmMinutes: Int?
    /// The mail this item was created from, if any.
    var source: MailSource?
    /// Minutes before the start at which the push reminder comes; `ReminderChoice.none` for no reminder.
    var remindMinutes = ReminderChoice.standard

    var isSeries: Bool { !weekdays.isEmpty }

    /// The item as a new entry, to put it back after it was deleted by mistake.
    var restoreDraft: CalendarItemDraft {
        CalendarItemDraft(
            id: nil, title: title, note: note ?? "", startsOn: startsOn, time: time, weekdays: weekdays,
            repeatUntil: repeatUntil, skipHolidays: skipHolidays, assigneeId: assigneeId, cashCents: cashCents,
            alarmMinutes: alarmMinutes, source: source, place: place ?? "",
            remindMinutes: remindMinutes
        )
    }
}

struct Holiday: Identifiable, Equatable {
    let id: String
    var name: String
    /// First and last day, `yyyy-MM-dd`.
    var startsOn: String
    var endsOn: String

    func contains(_ dayText: String) -> Bool {
        startsOn <= dayText && dayText <= endsOn
    }
}

/// A pickup that differs on a single day, like one changed occurrence of a series.
enum PickupOverride: Equatable {
    /// The pickup is at this time on that day.
    case time(TimeOfDay)
    /// There is no pickup on that day.
    case cancelled
}

/// Everything the week and today screens are built from.
struct CalendarData {
    var items: [StoredCalendarItem] = []
    /// Tasks that have a due date; the week view shows them on their day.
    var datedTasks: [TaskItem] = []
    var pickups: [Weekday: TimeOfDay] = [:]
    var holidays: [Holiday] = []
    /// Account (member id) that picks up on a day, by `yyyy-MM-dd`. A missing day means nobody is entered yet.
    var pickupDrivers: [String: String] = [:]
    /// Changes of the pickup on single days, by `yyyy-MM-dd`.
    var pickupOverrides: [String: PickupOverride] = [:]
    /// Minutes before the pickup at which the person who picks up gets the reminder.
    var remindMinutes = 30
    /// What to take along, by weekday and start day (the rhythm), and for single days by `yyyy-MM-dd`.
    var pickupNotes: [PickupNote] = []
    var pickupNoteOverrides: [String: String] = [:]
    /// Entries whose cash is already at hand, as `<item id>-<yyyy-MM-dd>` (the id of the week entry).
    var cashReady: Set<String> = []
    /// Entries that are cancelled ("ausgefallen"), as `<item id>-<yyyy-MM-dd>`: they stay visible, marked.
    var cancelled: Set<String> = []
    /// Times away of people of the family; the pickup of a child that is away is dropped.
    var absences: [Absence] = []
    /// Minutes before the pickup at which the person who picks up gets an alarm. Nil: no alarm.
    var pickupAlarmMinutes: Int?
    /// The child this pickup data belongs to. Nil while no child has a pickup yet.
    var child: PickupChild?
    /// The way to school of this child ("Wegbringen").
    var dropoff = DropoffData()

    /// How the pickup is called: "Abholung Kim".
    var pickupLabel: String { child?.label ?? tr("Abholung", "Pickup") }
}

/// A child of the household that has a pickup.
struct PickupChild: Identifiable, Hashable {
    /// The id of the person (`UUID.uuidString`, upper case).
    let id: String
    let name: String

    var label: String { tr("Abholung \(name)", "Pickup \(name)") }
}

/// Input of the task form. A nil id creates a new task.
struct TaskDraft {
    var id: String?
    var title: String
    var assigneeId: String?
    /// `yyyy-MM-dd` or nil for "no date".
    var dueOn: String?
    var cashCents: Int?
    /// `HH:mm`, only meaningful together with `dueOn`.
    var dueTime: String?
    /// Minutes before `dueTime` at which the assigned person's phone rings an alarm. Nil: no alarm.
    var alarmMinutes: Int?
    /// Set when the task comes from a mail suggestion. Only used when creating.
    var source: MailSource?
    /// A free note; empty for none.
    var note = ""

    /// The longest note the database accepts.
    static let noteLimit = 500

    /// A note as it is saved: without surrounding blanks and not longer than `noteLimit`.
    static func cleanedNote(_ text: String) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(noteLimit))
    }
}

/// Input of the calendar item form. A nil id creates a new item.
struct CalendarItemDraft {
    var id: String?
    var title: String
    var note: String
    var startsOn: String
    var time: TimeOfDay
    var weekdays: Set<Weekday>
    var repeatUntil: String?
    var skipHolidays: Bool
    var assigneeId: String?
    var cashCents: Int?
    var alarmMinutes: Int?
    /// Set when the item comes from a mail suggestion. Only used when creating.
    var source: MailSource?
    /// Where it takes place; empty for none.
    var place = ""
    /// Minutes before the start for the push reminder; `ReminderChoice.none` for none.
    var remindMinutes = ReminderChoice.standard

    /// The longest place the database accepts.
    static let placeLimit = 100

    /// A place as it is saved: without surrounding blanks and not longer than `placeLimit`.
    static func cleanedPlace(_ text: String) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(placeLimit))
    }
}

/// How long before an appointment the reminder push comes. Stored as minutes; -1 means no reminder.
enum ReminderChoice {
    static let none = -1
    /// What an appointment gets if nothing else is chosen (the same as before the choice existed).
    static let standard = 60
    /// The choices of the form, in the order they are shown. The database accepts exactly these values.
    static let all: [Int] = [none, 15, 30, 60, 120, 1440]

    static func title(_ minutes: Int) -> String {
        switch minutes {
        case none: tr("Keine", "None")
        case 15, 30: tr("\(minutes) Minuten vorher", "\(minutes) minutes before")
        case 60: tr("1 Stunde vorher", "1 hour before")
        case 120: tr("2 Stunden vorher", "2 hours before")
        case 1440: tr("1 Tag vorher", "1 day before")
        default: tr("\(minutes) Minuten vorher", "\(minutes) minutes before")
        }
    }

    /// A value from the database or a backup: unknown or missing counts as the standard.
    static func clean(_ minutes: Int?) -> Int {
        guard let minutes, all.contains(minutes) else { return standard }
        return minutes
    }
}
