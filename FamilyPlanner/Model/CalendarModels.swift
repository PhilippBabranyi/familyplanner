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

    var isSeries: Bool { !weekdays.isEmpty }

    /// The item as a new entry, to put it back after it was deleted by mistake.
    var restoreDraft: CalendarItemDraft {
        CalendarItemDraft(
            id: nil, title: title, note: note ?? "", startsOn: startsOn, time: time, weekdays: weekdays,
            repeatUntil: repeatUntil, skipHolidays: skipHolidays, assigneeId: assigneeId, cashCents: cashCents,
            alarmMinutes: alarmMinutes, source: source, place: place ?? ""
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

    /// How the pickup is called: "Pickup Kim".
    var pickupLabel: String { child?.label ?? "Pickup" }
}

/// A child of the household that has a pickup.
struct PickupChild: Identifiable, Equatable {
    /// The id of the person (`UUID.uuidString`, upper case).
    let id: String
    let name: String

    var label: String { "Pickup \(name)" }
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

    /// The longest place the database accepts.
    static let placeLimit = 100

    /// A place as it is saved: without surrounding blanks and not longer than `placeLimit`.
    static func cleanedPlace(_ text: String) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(placeLimit))
    }
}
