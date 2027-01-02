import Foundation

/// What the Home Screen widget shows at a given moment. The phone app only leaves a snapshot with today and the six
/// following days; the widget picks the day that is "today" now, so it stays right even if the app was not opened
/// for days (as long as the week in the snapshot reaches).
struct WidgetContent: Equatable {
    enum State: Equatable {
        /// The app never left a snapshot (not opened yet, or no shared folder).
        case noData
        /// The snapshot is older than its week reaches: the app has to be opened once.
        case outdated
        /// The day that is today now (from the snapshot itself, or from its week if the app was not opened since).
        case day(TodaySnapshot)
    }

    let state: State
    /// The entries that are still ahead (or have no time), open ones first, at most `limit`.
    let upcoming: [TodaySnapshot.Entry]
    /// How many entries are left beyond `upcoming`.
    let more: Int

    /// How many entries are still ahead today.
    var remaining: Int { upcoming.count + more }

    /// One short line for the inline lock screen widget: an open pickup first, then the next entry.
    var inlineLine: String {
        switch state {
        case .noData, .outdated:
            return tr("App öffnen", "Open app")
        case let .day(day):
            if day.pickupOpen == true { return tr("🚗 Abholung offen", "🚗 Pickup open") }
            if let next = upcoming.first { return "\(next.time ?? "•") \(next.title)" }
            return day.holiday.map { tr("Ferien: \($0)", "Holiday: \($0)") }
                ?? tr("Nichts mehr geplant", "Nothing left")
        }
    }

    /// The big number of the round lock screen widget: what is left today. Nil if the app has to be opened.
    var circularCount: Int? {
        if case .day = state { return remaining }
        return nil
    }

    /// True if there is a pickup today and nobody is entered for it.
    var pickupIsOpen: Bool {
        if case let .day(day) = state { return day.pickupOpen == true }
        return false
    }

    static func make(
        snapshot: TodaySnapshot?, now: Date, limit: Int, calendar: Calendar = .current
    ) -> WidgetContent {
        guard let snapshot else { return WidgetContent(state: .noData, upcoming: [], more: 0) }
        guard let (day, _) = snapshot.dayForToday(now: now, calendar: calendar) else {
            return WidgetContent(state: .outdated, upcoming: [], more: 0)
        }
        let minutes = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
        let ahead = day.entries.filter { entry in
            if entry.cancelled == true { return false }
            if entry.isDone { return false }
            guard let time = entry.time, let start = minutesOfDay(time) else { return true }
            // An appointment that began is no longer "next", an open task with a time stays until done.
            return entry.isTask || start >= minutes
        }
        return WidgetContent(
            state: .day(day), upcoming: Array(ahead.prefix(limit)), more: max(0, ahead.count - limit)
        )
    }

    /// When the widget has to look again: after each time of the day that passes, and at midnight.
    static func refreshDates(
        snapshot: TodaySnapshot?, now: Date, calendar: Calendar = .current
    ) -> [Date] {
        let midnight = calendar.nextDate(
            after: now, matching: DateComponents(hour: 0, minute: 0), matchingPolicy: .nextTime
        )
        var dates: [Date] = []
        if let snapshot, calendar.isDate(snapshot.madeAt, inSameDayAs: now) {
            for entry in snapshot.entries {
                guard let time = entry.time, let start = minutesOfDay(time) else { continue }
                // One minute after the start, when the entry is no longer ahead.
                let after = start + 1
                guard after < 24 * 60 else { continue }
                let moment = calendar.date(bySettingHour: after / 60, minute: after % 60, second: 0, of: now)
                if let moment, moment > now { dates.append(moment) }
            }
        }
        if let midnight { dates.append(midnight) }
        return Array(Set(dates)).sorted()
    }

    private static func minutesOfDay(_ text: String) -> Int? {
        let parts = text.split(separator: ":")
        guard parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]) else { return nil }
        return hour * 60 + minute
    }
}
