import Foundation

/// The way to school ("Wegbringen"): the same functions as the pickup, kept next to it per child.
struct DropoffData: Equatable {
    /// The usual time when the day has no entry yet: they can be brought from 8:00, and must be there by 8:30.
    static let standardTime = TimeOfDay.at(8, 30)

    var times: [Weekday: TimeOfDay] = [:]
    /// Account (member id) that brings the child on a day, by `yyyy-MM-dd`.
    var drivers: [String: String] = [:]
    /// Changes of single days, by `yyyy-MM-dd`.
    var overrides: [String: PickupOverride] = [:]
    /// Who brings the child when nobody is entered for a day. Nil: nobody.
    var defaultDriver: String?
    /// Minutes before the drop-off at which the driver gets the reminder.
    var remindMinutes = 30
}

extension CalendarData {
    /// The drop-off dressed as a pickup, so that the week builder and the plan can be used unchanged.
    /// The standing driver is entered for every day of the weeks that are asked for (`days`) without an entry.
    func dropoffView(days: [String]) -> CalendarData {
        var view = self
        view.pickups = dropoff.times
        view.pickupDrivers = dropoff.drivers
        if let standing = dropoff.defaultDriver {
            for day in days where view.pickupDrivers[day] == nil { view.pickupDrivers[day] = standing }
        }
        view.pickupOverrides = dropoff.overrides
        view.remindMinutes = dropoff.remindMinutes
        view.pickupNotes = []
        view.pickupNoteOverrides = [:]
        view.pickupAlarmMinutes = nil
        return view
    }
}

enum DropoffPlan {
    /// The plan of the week of `weekStart` for the drop-off of one child: holidays and absences are handled
    /// like for the pickup.
    static func make(data: CalendarData, weekStart: Date, calendar: Calendar) -> WeekPlan {
        let days = Weekday.allCases.map { day -> String in
            let date = WeekBuilder.date(of: day, weekStart: weekStart, calendar: calendar)
            return WeekBuilder.isoString(date, calendar: calendar)
        }
        return WeekBuilder.plan(data: data.dropoffView(days: days), weekStart: weekStart, calendar: calendar)
    }

    /// How the drop-off is called: "Wegbringen Kim".
    static func label(of child: PickupChild?) -> String {
        child.map { tr("Wegbringen \($0.name)", "Drop-off \($0.name)") } ?? tr("Wegbringen", "Drop-off")
    }
}
