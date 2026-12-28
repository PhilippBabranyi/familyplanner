import Foundation
@testable import FamilyPlanner

/// Shortcuts for the tests: a day of the shown week by its name instead of its date.
@MainActor
extension WeekViewModel {
    private func iso(_ day: Weekday) -> String { FormDates.iso(shownDate(of: day)) }

    func setPickupDriver(day: Weekday, memberId: String?, child: String? = nil) async -> Bool {
        await setPickupDriver(dayText: iso(day), memberId: memberId, child: child)
    }

    func setPickupOverride(day: Weekday, override: PickupOverride?, child: String? = nil) async -> Bool {
        let dayText = iso(day)
        return await change("") { try await $0.setPickupOverride(day: dayText, override: override, child: child) }
    }

    func setBringNote(day: Weekday, note: String?, child: String? = nil) async -> Bool {
        let dayText = iso(day)
        return await change("") { try await $0.setPickupNoteOverride(day: dayText, note: note, child: child) }
    }

    func setDropoffDriver(day: Weekday, memberId: String?, child: String? = nil) async -> Bool {
        let dayText = iso(day)
        return await change("") { try await $0.setDropoffDriver(day: dayText, memberId: memberId, child: child) }
    }

    func setDropoffOverride(day: Weekday, override: PickupOverride?, child: String? = nil) async -> Bool {
        let dayText = iso(day)
        return await change("") { try await $0.setDropoffOverride(day: dayText, override: override, child: child) }
    }

    func shownDropoffPlan(for child: String? = nil) -> WeekPlan {
        DropoffPlan.make(data: calendarData(for: child), weekStart: shownWeekStart, calendar: calendar)
    }

    /// Name of the person who picks up on a day of the shown week.
    func driverName(on day: Weekday, child: String? = nil) -> String? {
        accountName(shownWeekPlan(for: child).driverByDay[day])
    }

    /// Name of the person who brings the child on a day of the shown week.
    func dropoffDriverName(on day: Weekday, child: String? = nil) -> String? {
        accountName(shownDropoffPlan(for: child).driverByDay[day])
    }
}
