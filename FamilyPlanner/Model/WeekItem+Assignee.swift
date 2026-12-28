import Foundation

/// Whether a time of day lies behind us.
enum DayTime {
    /// True on an earlier day, or today at an earlier time.
    static func isOver(_ time: TimeOfDay, on day: String, now: Date, calendar: Calendar) -> Bool {
        let today = WeekBuilder.isoString(now, calendar: calendar)
        if day != today { return day < today }
        let parts = calendar.dateComponents([.hour, .minute], from: now)
        guard let current = TimeOfDay(hour: parts.hour ?? 0, minute: parts.minute ?? 0) else { return false }
        return time < current
    }
}

extension WeekItem {
    /// True for an appointment that is over. Tasks never count (they have their own tick when done).
    func isPast(on day: String, now: Date, calendar: Calendar) -> Bool {
        taskId == nil && DayTime.isOver(time, on: day, now: now, calendar: calendar)
    }
}
