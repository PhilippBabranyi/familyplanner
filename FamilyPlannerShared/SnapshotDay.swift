import Foundation

extension TodaySnapshot {
    /// The day of this snapshot that is "today" at `now`: the snapshot itself on the day it was made, one of the
    /// days of its week after that. `offset` counts the days since the snapshot was made. Nil if the week does
    /// not reach that far (or the snapshot is from the future): then the phone app has to be opened once.
    func dayForToday(now: Date, calendar: Calendar = .current) -> (day: TodaySnapshot, offset: Int)? {
        let offset = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: madeAt), to: calendar.startOfDay(for: now)
        ).day ?? 0
        if offset == 0 { return (self, 0) }
        guard offset > 0, let week = days, offset <= week.count else { return nil }
        return (week[offset - 1], offset)
    }
}
