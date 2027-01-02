import Foundation

// The pickup of the children. Every function that is about one child takes the child's id; nil means the first
// child, which is what the screens use as long as there is only one.

@MainActor
extension WeekViewModel {
    /// The data of the first child (or without pickup data if no child is set up).
    var data: CalendarData { calendars.first ?? CalendarData() }

    /// The children that have a pickup.
    var children: [PickupChild] { calendars.compactMap(\.child) }

    /// The data of one child; the first child's if the id is nil or unknown.
    func calendarData(for child: String?) -> CalendarData {
        calendars.first { $0.child?.id == child } ?? data
    }

    /// The plan of the current week (items and the pickup of one child).
    func weekPlan(for child: String? = nil) -> WeekPlan {
        WeekBuilder.plan(data: calendarData(for: child), weekStart: weekStart, calendar: calendar)
    }

    var plan: WeekPlan { weekPlan() }

    /// The plan of the week that the week screen shows.
    func shownWeekPlan(for child: String? = nil) -> WeekPlan {
        WeekBuilder.plan(data: calendarData(for: child), weekStart: shownWeekStart, calendar: calendar)
    }

    var shownPlan: WeekPlan { shownWeekPlan() }

    /// How the pickup is called, e.g. "Abholung Kim".
    func childLabel(for child: String? = nil) -> String { calendarData(for: child).pickupLabel }

    var pickupLabel: String { childLabel() }

    func savePickups(_ times: [Weekday: TimeOfDay], remindMinutes: Int? = nil, child: String? = nil) async -> Bool {
        await change(tr("Die Abholzeiten konnten nicht gespeichert werden.", "The pickup times could not be saved.")) {
            try await $0.setPickupTimes(times, child: child)
            if let remindMinutes { try await $0.setPickupReminder(minutes: remindMinutes, child: child) }
        }
    }

    /// Enters who picks up on any day (`yyyy-MM-dd`), or nobody (nil).
    func setPickupDriver(dayText: String, memberId: String?, child: String? = nil) async -> Bool {
        await change(tr("Die Abholung konnte nicht gespeichert werden.", "The pickup could not be saved.")) {
            try await $0.setPickupDriver(day: dayText, memberId: memberId, child: child)
        }
    }

    /// Pickups of today (if not yet over) and tomorrow that nobody has taken over. They show up in the bell.
    func openPickups(now: Date = Date()) -> [OpenPickup] {
        let parts = calendar.dateComponents([.hour, .minute], from: now)
        let current = TimeOfDay.at(parts.hour ?? 0, parts.minute ?? 0)
        var result: [OpenPickup] = []
        for entry in calendars {
            for offset in 0...1 {
                guard let date = calendar.date(byAdding: .day, value: offset, to: now) else { continue }
                let start = WeekBuilder.weekStart(containing: date, calendar: calendar)
                let entryPlan = WeekBuilder.plan(data: entry, weekStart: start, calendar: calendar)
                let day = WeekBuilder.weekday(of: date, calendar: calendar)
                guard entryPlan.pickupMark(on: day) == .open, let time = entryPlan.pickupTime(on: day) else { continue }
                if offset == 0 && time < current { continue }
                let dayText = WeekBuilder.isoString(date, calendar: calendar)
                result.append(OpenPickup(dayText: dayText, time: time, isToday: offset == 0, child: entry.child))
            }
        }
        return result
    }

    func accountName(_ id: String?) -> String? {
        guard let id else { return nil }
        return accounts.first { $0.id == id }?.name ?? "jemand"
    }

    func members() async -> [Member] {
        (try? await source.loadMembers()) ?? []
    }

    func storedItem(id: String) -> StoredCalendarItem? {
        data.items.first { $0.id == id }
    }
}
