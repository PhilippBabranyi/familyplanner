import Foundation

// The entries of a day, as Home and the week show them: appointments, tasks and the ways to school and back, all in
// one list.

@MainActor
extension WeekViewModel {
    /// The current time. The demo stands still at the beginning of its day, so that its pages are always the same.
    var currentTime: Date { clock?() ?? today }

    /// What is still ahead today. An appointment or a way leaves Home when its time has come, a task when it is done.
    func homeDay(at now: Date) -> HomeDay {
        HomeDay(entries(ofWeek: weekStart, at: now)[todayWeekday] ?? [])
    }

    /// Everything of the week that begins on `start`, day by day and by time.
    func entries(ofWeek start: Date, at now: Date) -> [Weekday: [DayEntry]] {
        let items = WeekBuilder.plan(data: data, weekStart: start, calendar: calendar)
        let ways = calendars.map { entry in
            ChildWays(
                child: entry.child,
                dropoff: DropoffPlan.make(data: entry, weekStart: start, calendar: calendar),
                pickup: WeekBuilder.plan(data: entry, weekStart: start, calendar: calendar)
            )
        }
        var result: [Weekday: [DayEntry]] = [:]
        for day in Weekday.allCases {
            let dayText = self.dayText(of: day, inWeek: start)
            var entries = items.items(on: day).map { item in
                DayEntry(item, isOver: item.isPast(on: dayText, now: now, calendar: calendar))
            }
            for way in ways {
                let there = DayWay(direction: .dropoff, day: dayText, child: way.child)
                let back = DayWay(direction: .pickup, day: dayText, child: way.child)
                entries += [
                    entry(of: there, plan: way.dropoff, on: day, at: now),
                    entry(of: back, plan: way.pickup, on: day, at: now)
                ].compactMap { $0 }
            }
            result[day] = DayEntry.sorted(entries)
        }
        return result
    }

    /// The ways of one child in a week.
    private struct ChildWays {
        let child: PickupChild?
        let dropoff: WeekPlan
        let pickup: WeekPlan
    }

    /// The day as `yyyy-MM-dd`.
    func dayText(of day: Weekday, inWeek start: Date) -> String {
        WeekBuilder.isoString(WeekBuilder.date(of: day, weekStart: start, calendar: calendar), calendar: calendar)
    }

    /// The way as a line of the day, nil if there is none on that day. One that does not take place stays as a line.
    private func entry(of way: DayWay, plan: WeekPlan, on day: Weekday, at now: Date) -> DayEntry? {
        let usual = plan.pickup.time(on: day)
        let isCancelled = plan.overrideByDay[day] == .cancelled
        guard let time = isCancelled ? usual : plan.pickupTime(on: day) else { return nil }
        let isOver = DayTime.isOver(time, on: way.day, now: now, calendar: calendar)
        let driver = accountName(plan.availableDriver(on: day))
        var parts: [String] = []
        if isCancelled { parts.append(EntryWords.cancelled) }
        if !isCancelled, time != usual {
            parts.append(usual.map { tr("statt \($0) Uhr", "instead of \($0)") }
                ?? tr("nur an diesem Tag", "only on this day"))
        }
        if !isCancelled, driver == nil, let away = accountName(plan.driverByDay[day]) {
            parts.append(tr("\(away) ist abwesend", "\(away) is away"))
        }
        if !isCancelled, way.direction == .pickup, let bring = plan.bringByDay[day] { parts.append(bring) }
        return DayEntry(
            id: way.id, kind: .way(way), time: time, title: way.title,
            detail: parts.isEmpty ? nil : parts.joined(separator: " · "), person: driver, isOver: isOver,
            isCancelled: isCancelled, isOpen: driver == nil && !isOver && !isCancelled
        )
    }
}
