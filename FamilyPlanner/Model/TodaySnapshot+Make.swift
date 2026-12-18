import Foundation

extension TodaySnapshot {
    /// Builds what the watch shows for the day of `now` from the loaded calendar data.
    static func make(
        calendars: [CalendarData],
        members: [Member],
        now: Date,
        calendar: Calendar = WeekBuilder.calendar()
    ) -> TodaySnapshot {
        let weekStart = WeekBuilder.weekStart(containing: now, calendar: calendar)
        let day = WeekBuilder.weekday(of: now, calendar: calendar)
        let plans = (calendars.isEmpty ? [CalendarData()] : calendars).map {
            (data: $0, plan: WeekBuilder.plan(data: $0, weekStart: weekStart, calendar: calendar))
        }
        // Items and tasks are the same for every child, so the first plan is enough for them.
        let first = plans[0].plan
        let items = first.items(on: day)
        let timed = items.filter(\.hasTime)
        let untimed = items.filter { !$0.hasTime }
        let cash = first.cashNeededCents(on: day)
        return TodaySnapshot(
            dayTitle: dayTitle(now, calendar: calendar),
            madeAt: now,
            holiday: first.holidays[day],
            pickup: plans.compactMap { pickupLine($0.data, $0.plan, day, members) }.joined(separator: "\n").nilIfEmpty,
            entries: (timed + untimed).map(entry),
            cash: cash > 0 ? "Bargeld heute: \(formattedEuros(cents: cash))" : nil,
            pickupOpen: plans.contains {
                $0.plan.pickupTime(on: day) != nil && $0.plan.availableDriver(on: day) == nil
            },
            away: awayLine(first.absences[day] ?? [], members: members)
        )
    }

    /// "Skiurlaub · Sam, Alex" for each absence of the day, one per line. Nil if nobody is away.
    static func awayLine(_ absences: [Absence], members: [Member]) -> String? {
        let lines = absences.map { absence -> String in
            let names = absence.people.map { id in
                members.first { $0.id.caseInsensitiveCompare(id) == .orderedSame }?.name ?? "jemand"
            }.sorted()
            return "\(absence.title) · \(names.isEmpty ? "Familie" : names.joined(separator: ", "))"
        }
        return lines.joined(separator: "\n").nilIfEmpty
    }

    /// Today plus the six following days, so that the watch can show the week.
    static func makeWithWeek(
        calendars: [CalendarData],
        members: [Member],
        now: Date,
        shopping: [ShoppingItem]? = nil,
        calendar: Calendar = WeekBuilder.calendar()
    ) -> TodaySnapshot {
        var today = make(calendars: calendars, members: members, now: now, calendar: calendar)
        today.shopping = shopping.map(shoppingLines)
        today.days = (1...6).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: now).map {
                make(calendars: calendars, members: members, now: $0, calendar: calendar)
            }
        }
        return today
    }

    /// The open items in the order of the shopping list (by category), so that the watch shows what the phone shows.
    /// Only the first ones are sent: the watch is for the quick look in the shop, not for a long list.
    static let shoppingLimit = 40

    static func shoppingLines(_ items: [ShoppingItem]) -> [ShoppingLine] {
        ShoppingList(items: items).sections
            .filter { $0.title != ShoppingList.basketTitle }
            .flatMap(\.items)
            .prefix(shoppingLimit)
            .map { ShoppingLine(id: $0.id, name: $0.name, quantity: $0.quantity) }
    }

    private static func entry(_ item: WeekItem) -> Entry {
        Entry(
            id: item.id,
            time: item.hasTime ? item.time.description : nil,
            title: item.title,
            who: item.assignee,
            isTask: item.taskId != nil,
            isDone: item.isDone,
            taskId: item.taskId,
            colorIndex: item.assignee.map { AssigneePalette.index(for: $0) },
            cancelled: item.cancelled ? true : nil,
            note: item.note?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        )
    }

    private static func pickupLine(
        _ data: CalendarData,
        _ plan: WeekPlan,
        _ day: Weekday,
        _ members: [Member]
    ) -> String? {
        guard let time = plan.pickupTime(on: day) else { return nil }
        let name = { (id: String) in members.first { $0.id == id }?.name ?? "jemand" }
        if plan.driverAwayDays.contains(day), let away = plan.driverByDay[day] {
            return "\(data.pickupLabel) \(time) · \(name(away)) ist abwesend, noch niemand eingetragen"
        }
        let who = plan.driverByDay[day].map(name)
        return "\(data.pickupLabel) \(time) · \(who ?? "noch niemand eingetragen")"
    }

    private static func dayTitle(_ date: Date, calendar: Calendar) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "EEEE, d. MMMM"
        return formatter.string(from: date)
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
