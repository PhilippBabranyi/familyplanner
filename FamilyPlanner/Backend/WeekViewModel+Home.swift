import Foundation

// What Home shows of today and what can be decided there.

@MainActor
extension WeekViewModel {
    /// The current time. The demo stands still at the beginning of its day, so that its Home is always the same.
    var currentTime: Date { clock?() ?? today }

    /// What is still ahead today. An appointment or a way leaves Home when its time has come, a task when it is done.
    func homeDay(at now: Date) -> HomeDay {
        var day = HomeDay()
        let parts = calendar.dateComponents([.hour, .minute], from: now)
        let current = TimeOfDay.at(parts.hour ?? 0, parts.minute ?? 0)
        let todayText = WeekBuilder.isoString(today, calendar: calendar)
        for item in plan.items(on: todayWeekday) where !item.cancelled {
            if item.isDone || item.isPast(on: todayText, now: now, calendar: calendar) {
                day.hasFinishedSomething = true
            } else {
                day.entries.append(HomeEntry(item))
            }
        }
        for entry in calendars {
            add(.dropoff, of: entry, plan: dropoffPlan(for: entry.child?.id), current: current, to: &day)
            add(.pickup, of: entry, plan: weekPlan(for: entry.child?.id), current: current, to: &day)
        }
        day.questions.sort { $0.time < $1.time }
        // What has no time comes last. Entries at the same time keep their order.
        day.entries = day.entries.enumerated().sorted { one, other in
            switch (one.element.time, other.element.time) {
            case let (first?, second?) where first != second: return first < second
            case (_?, nil): return true
            case (nil, _?): return false
            default: return one.offset < other.offset
            }
        }.map(\.element)
        return day
    }

    /// A way with a person is an entry, a way without one is a question.
    private func add(
        _ way: HomeQuestion.Way, of data: CalendarData, plan: WeekPlan, current: TimeOfDay, to day: inout HomeDay
    ) {
        guard let time = plan.pickupTime(on: todayWeekday) else { return }
        guard time >= current else {
            day.hasFinishedSomething = true
            return
        }
        let bring = way == .pickup ? plan.bringByDay[todayWeekday] : nil
        guard let driver = accountName(plan.availableDriver(on: todayWeekday)) else {
            day.questions.append(HomeQuestion(way: way, time: time, child: data.child, bring: bring))
            return
        }
        day.entries.append(HomeEntry(
            id: "\(way.rawValue)-\(data.child?.id ?? "")", kind: .way, time: time,
            title: way == .pickup ? data.pickupLabel : DropoffPlan.label(of: data.child), detail: bring, person: driver
        ))
    }

    /// Somebody takes over today's way that Home asks for.
    func answer(_ question: HomeQuestion, with member: Member) async -> Bool {
        let dayText = WeekBuilder.isoString(today, calendar: calendar)
        switch question.way {
        case .dropoff:
            return await setDropoffDriver(dayText: dayText, memberId: member.id, child: question.child?.id)
        case .pickup:
            return await setPickupDriver(dayText: dayText, memberId: member.id, child: question.child?.id)
        }
    }
}
