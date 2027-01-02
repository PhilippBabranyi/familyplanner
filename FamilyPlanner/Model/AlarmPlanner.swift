import Foundation

/// One alarm that has to ring on this phone.
struct PlannedAlarm: Equatable {
    /// Stable name of the thing the alarm is for, e.g. the week entry id. The same key means the same alarm.
    let key: String
    let fireAt: Date
    let title: String
}

/// Works out which alarms belong on the phone of one person: the entries that are for this person and have an
/// alarm, and the pickups of the days this person picks up. Only the coming days are planned; the list is made
/// again every time the app loads the week.
enum AlarmPlanner {
    /// How many days ahead alarms are set.
    static let daysAhead = 7

    static func alarms(
        for memberId: String,
        calendars: [CalendarData],
        now: Date,
        calendar: Calendar = WeekBuilder.calendar()
    ) -> [PlannedAlarm] {
        guard let first = calendars.first else { return [] }
        let horizon = calendar.date(byAdding: .day, value: daysAhead, to: now) ?? now
        var result: [PlannedAlarm] = []
        for weekStart in weekStarts(from: now, to: horizon, calendar: calendar) {
            // Items and tasks are the same for every child, so one calendar is enough for them.
            result += entryAlarms(memberId, data: first, weekStart: weekStart, calendar: calendar)
            for data in calendars {
                result += pickupAlarms(memberId, data: data, weekStart: weekStart, calendar: calendar)
            }
        }
        return result
            .filter { $0.fireAt > now && $0.fireAt <= horizon }
            .sorted { $0.fireAt < $1.fireAt }
    }

    /// The alarms for the signed-in person; none if nobody is known.
    static func planned(memberId: String?, calendars: [CalendarData], now: Date) -> [PlannedAlarm] {
        guard let memberId else { return [] }
        return alarms(for: memberId, calendars: calendars, now: now)
    }

    private static func weekStarts(from start: Date, to end: Date, calendar: Calendar) -> [Date] {
        var starts: [Date] = []
        var week = WeekBuilder.weekStart(containing: start, calendar: calendar)
        while week <= end {
            starts.append(week)
            guard let next = calendar.date(byAdding: .day, value: 7, to: week) else { break }
            week = next
        }
        return starts
    }

    private static func entryAlarms(
        _ memberId: String, data: CalendarData, weekStart: Date, calendar: Calendar
    ) -> [PlannedAlarm] {
        let plan = WeekBuilder.plan(data: data, weekStart: weekStart, calendar: calendar)
        var result: [PlannedAlarm] = []
        for day in Weekday.allCases {
            let date = WeekBuilder.date(of: day, weekStart: weekStart, calendar: calendar)
            for item in plan.items(on: day) {
                guard let minutes = item.alarmMinutes, item.assigneeId == memberId, item.hasTime, !item.isDone,
                      !item.cancelled,
                      let fire = fireDate(on: date, at: item.time, minutes: minutes, calendar: calendar)
                else { continue }
                result.append(PlannedAlarm(key: item.id, fireAt: fire, title: "\(item.title) um \(item.time)"))
            }
        }
        return result
    }

    private static func pickupAlarms(
        _ memberId: String, data: CalendarData, weekStart: Date, calendar: Calendar
    ) -> [PlannedAlarm] {
        guard let minutes = data.pickupAlarmMinutes else { return [] }
        let plan = WeekBuilder.plan(data: data, weekStart: weekStart, calendar: calendar)
        var result: [PlannedAlarm] = []
        for day in Weekday.allCases where plan.availableDriver(on: day) == memberId {
            let date = WeekBuilder.date(of: day, weekStart: weekStart, calendar: calendar)
            guard let time = plan.pickupTime(on: day),
                  let fire = fireDate(on: date, at: time, minutes: minutes, calendar: calendar)
            else { continue }
            let dayText = WeekBuilder.isoString(date, calendar: calendar)
            result.append(PlannedAlarm(
                key: "pickup-\(data.child?.id ?? "-")-\(dayText)",
                fireAt: fire,
                title: tr("Zeit zum Losfahren: \(data.pickupLabel) um \(time)",
                          "Time to leave: \(data.pickupLabel) at \(time)")
            ))
        }
        return result
    }

    /// `minutes` before `time` on the given day.
    private static func fireDate(on day: Date, at time: TimeOfDay, minutes: Int, calendar: Calendar) -> Date? {
        guard let start = calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: day) else {
            return nil
        }
        return calendar.date(byAdding: .minute, value: -minutes, to: start)
    }
}
