/// Optional label on a week item.
enum ItemTag: Equatable {
    case homeAssistant
    /// Cash needed for this item, in cents.
    case cash(cents: Int)
}

struct WeekItem: Identifiable {
    let id: String
    let time: TimeOfDay
    let title: String
    var note: String?
    /// Where it takes place, nil for no place.
    var place: String?
    /// Display name of the person the item is for, nil if it is for everyone.
    var assignee: String?
    var tag: ItemTag?
    /// The stored item this entry comes from, nil for demo entries.
    var sourceId: String?
    /// The task this entry comes from; nil for calendar items.
    var taskId: String?
    var isDone = false
    /// False for a task without a time of day.
    var hasTime = true
    /// The day of this entry, `yyyy-MM-dd`. Nil for demo entries.
    var dayText: String?
    /// True once the cash for this entry is at hand.
    var cashReady = false
    /// True if the event is marked as cancelled for this day. It stays in the list, crossed out.
    var cancelled = false
    /// Who the entry is for (member id) and the alarm that was set for that person.
    var assigneeId: String?
    var alarmMinutes: Int?
}

/// How a day's pickup is marked: red when nobody is entered, orange when it differs from the weekly plan,
/// otherwise in the colour of the person who picks up.
enum PickupMark: Equatable {
    case open
    case changed
    case assigned
}

/// All items of one week plus the pickup schedule.
struct WeekPlan {
    var pickup: PickupSchedule
    var itemsByDay: [Weekday: [WeekItem]]
    /// Holidays by weekday of this week (value is the holiday name). No pickup on these days.
    var holidays: [Weekday: String] = [:]
    /// Account (member id) that picks up, by weekday of this week. A missing day means nobody is entered yet.
    var driverByDay: [Weekday: String] = [:]
    /// Changes of the pickup on single days of this week.
    var overrideByDay: [Weekday: PickupOverride] = [:]
    /// What to take along, by weekday of this week.
    var bringByDay: [Weekday: String] = [:]
    /// Days of this week whose note was set for that single day.
    var bringChangedDays: Set<Weekday> = []
    /// The absences that include a weekday of this week (shown as a note; the child's pickup is already removed).
    var absences: [Weekday: [Absence]] = [:]
    /// Days on which the entered driver is away (an absence covers that person). Then nobody can pick up.
    var driverAwayDays: Set<Weekday> = []

    /// The person who can really pick up: entered and not away. Nil means the pickup is still open.
    func availableDriver(on day: Weekday) -> String? {
        driverAwayDays.contains(day) ? nil : driverByDay[day]
    }

    /// The mark of a day's pickup, nil if there is no pickup (and no change) on that day.
    func pickupMark(on day: Weekday) -> PickupMark? {
        if overrideByDay[day] == .cancelled { return .changed }
        guard pickupTime(on: day) != nil else { return nil }
        if availableDriver(on: day) == nil { return .open }
        return overrideByDay[day] == nil ? .assigned : .changed
    }

    /// The pickup time of a day: the change for that day if there is one, otherwise the weekly time.
    func pickupTime(on day: Weekday) -> TimeOfDay? {
        switch overrideByDay[day] {
        case let .time(time)?: return time
        case .cancelled?: return nil
        case nil: return pickup.time(on: day)
        }
    }

    /// Items of a day, earliest first.
    func items(on day: Weekday) -> [WeekItem] {
        (itemsByDay[day] ?? []).sorted { $0.time < $1.time }
    }

    /// Cash needed on a single day, in cents.
    func cashNeededCents(on day: Weekday) -> Int {
        items(on: day).reduce(0) { total, item in
            if case let .cash(cents)? = item.tag, !item.cancelled { return total + cents }
            return total
        }
    }

    /// Cash needed over the whole week, in cents.
    var cashNeededCents: Int {
        Weekday.allCases.reduce(0) { $0 + cashNeededCents(on: $1) }
    }

    /// Cash of the week that is not yet at hand, in cents.
    var cashMissingCents: Int {
        cashEntries.filter { !$0.isReady }.reduce(0) { $0 + $1.cents }
    }

    /// "Bargeld diese Woche: 60 € · noch 20 € zu besorgen", nil if the week needs no cash.
    var cashSummary: String? {
        guard cashNeededCents > 0 else { return nil }
        let base = "Bargeld diese Woche: \(formattedEuros(cents: cashNeededCents))"
        let missing = cashMissingCents
        if missing == 0 { return "\(base) · alles besorgt" }
        return "\(base) · noch \(formattedEuros(cents: missing)) zu besorgen"
    }

    /// Every cash entry of the week in day and time order, for the weekly cash overview.
    var cashEntries: [CashEntry] {
        Weekday.allCases.flatMap { day in
            items(on: day).compactMap { item in
                guard case let .cash(cents)? = item.tag, cents > 0, !item.cancelled else { return nil }
                return CashEntry(
                    id: item.id, day: day, title: item.title, cents: cents,
                    sourceId: item.sourceId ?? item.taskId, dayText: item.dayText, isReady: item.cashReady
                )
            }
        }
    }
}

/// One amount of cash to have at hand on a day of the week.
struct CashEntry: Identifiable, Equatable {
    let id: String
    let day: Weekday
    let title: String
    let cents: Int
    /// The stored item and day that the mark "at hand" belongs to. Nil: it cannot be marked.
    var sourceId: String?
    var dayText: String?
    var isReady = false
}
