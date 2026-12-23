import Foundation

extension WeekItem {
    /// True for items of another person: on the start screen they are shown paler.
    func isForSomeoneElse(than viewer: String?) -> Bool {
        guard let assignee else { return false }
        return assignee != viewer
    }
}

extension WeekItem {
    /// True for an appointment that is over: on an earlier day, or today at an earlier time. Tasks never count
    /// (they have their own tick when done).
    func isPast(on day: String, now: Date, calendar: Calendar) -> Bool {
        guard taskId == nil else { return false }
        let today = WeekBuilder.isoString(now, calendar: calendar)
        if day != today { return day < today }
        let parts = calendar.dateComponents([.hour, .minute], from: now)
        guard let current = TimeOfDay(hour: parts.hour ?? 0, minute: parts.minute ?? 0) else { return false }
        return time < current
    }
}
