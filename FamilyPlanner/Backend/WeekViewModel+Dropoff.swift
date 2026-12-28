import Foundation

// The drop-off ("Wegbringen") of the children. Like the pickup, every function that is about one child takes the
// child's id; nil means the first child.

@MainActor
extension WeekViewModel {
    /// The plan of the week that the week screen shows, for the drop-off of one child.
    func shownDropoffPlan(for child: String? = nil) -> WeekPlan {
        DropoffPlan.make(data: calendarData(for: child), weekStart: shownWeekStart, calendar: calendar)
    }

    /// The plan of the current week, for the drop-off of one child.
    func dropoffPlan(for child: String? = nil) -> WeekPlan {
        DropoffPlan.make(data: calendarData(for: child), weekStart: weekStart, calendar: calendar)
    }

    /// True if any child has a drop-off (or a changed one) on the day shown.
    func hasDropoff(on day: Weekday) -> Bool {
        children.contains { child in
            let plan = shownDropoffPlan(for: child.id)
            return plan.pickupTime(on: day) != nil || plan.overrideByDay[day] != nil
        }
    }

    /// Name of the person who brings the child on a day of the shown week.
    func dropoffDriverName(on day: Weekday, child: String? = nil) -> String? {
        accountName(shownDropoffPlan(for: child).driverByDay[day])
    }

    /// True if somebody is entered (or the standing driver) but is away that day.
    func dropoffDriverIsAway(on day: Weekday, child: String? = nil) -> Bool {
        shownDropoffPlan(for: child).driverAwayDays.contains(day)
    }

    /// The standing driver of a child (member id), nil for nobody.
    func dropoffDefaultDriver(child: String? = nil) -> String? {
        calendarData(for: child).dropoff.defaultDriver
    }

    func saveDropoffTimes(_ times: [Weekday: TimeOfDay], remindMinutes: Int, child: String? = nil) async -> Bool {
        await change("Die Zeiten zum Wegbringen konnten nicht gespeichert werden.") {
            try await $0.setDropoffTimes(times, remindMinutes: remindMinutes, child: child)
        }
    }

    func setDropoffDefaultDriver(memberId: String?, child: String? = nil) async -> Bool {
        await change("Wer standardmäßig wegbringt, konnte nicht gespeichert werden.") {
            try await $0.setDropoffDefaultDriver(memberId: memberId, child: child)
        }
    }

    /// Enters who brings the child on a day of the shown week, or nobody (nil: then the standing driver counts).
    func setDropoffDriver(day: Weekday, memberId: String?, child: String? = nil) async -> Bool {
        let dayText = FormDates.iso(shownDate(of: day))
        return await change("Das Wegbringen konnte nicht gespeichert werden.") {
            try await $0.setDropoffDriver(day: dayText, memberId: memberId, child: child)
        }
    }

    /// Changes the drop-off of one day of the shown week; nil goes back to the weekly time.
    func setDropoffOverride(day: Weekday, override: PickupOverride?, child: String? = nil) async -> Bool {
        let dayText = FormDates.iso(shownDate(of: day))
        return await change("Die Zeit zum Wegbringen konnte nicht gespeichert werden.") {
            try await $0.setDropoffOverride(day: dayText, override: override, child: child)
        }
    }

    /// Today's drop-offs, one per child that has one.
    var todayDropoffs: [TodayPickup] {
        calendars.compactMap { entry in
            let entryPlan = dropoffPlan(for: entry.child?.id)
            guard let time = entryPlan.pickupTime(on: todayWeekday), let mark = entryPlan.pickupMark(on: todayWeekday)
            else { return nil }
            return TodayPickup(
                label: DropoffPlan.label(of: entry.child), time: time,
                driver: accountName(entryPlan.availableDriver(on: todayWeekday)), mark: mark
            )
        }
    }
}
