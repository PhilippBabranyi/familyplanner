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
            cash: cash > 0 ? tr("Bargeld heute: \(formattedEuros(cents: cash))",
                           "Cash today: \(formattedEuros(cents: cash))") : nil,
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
                members.first { $0.id.caseInsensitiveCompare(id) == .orderedSame }?.name ?? tr("jemand", "someone")
            }.sorted()
            return "\(absence.title) · \(names.isEmpty ? tr("Familie", "Family") : names.joined(separator: ", "))"
        }
        return lines.joined(separator: "\n").nilIfEmpty
    }

    /// Today plus the six following days, so that the watch can show the week.
    static func makeWithWeek(
        calendars: [CalendarData],
        members: [Member],
        now: Date,
        lists: [WatchList]? = nil,
        calendar: Calendar = WeekBuilder.calendar()
    ) -> TodaySnapshot {
        var today = make(calendars: calendars, members: members, now: now, calendar: calendar)
        today.lists = lists
        today.days = (1...6).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: now).map {
                make(calendars: calendars, members: members, now: $0, calendar: calendar)
            }
        }
        // The watch has no language switch of its own; it follows whatever the phone shows.
        today.language = LanguageManager.shared.language.rawValue
        return today
    }

    /// Only the first items of a list and the first lists are sent: the watch is for a quick look.
    static let listLineLimit = 40
    static let watchListLimit = 12

    /// The lists as the watch shows them: only the open items, in the order of the list in the app (items without a
    /// heading first, then the headings).
    static func watchLists(_ lists: [(list: CustomList, items: [CustomListItem])]) -> [WatchList] {
        lists.prefix(watchListLimit).map { entry in
            // The same headings in the same order as in the app; a list without headings has none on the watch either.
            let open = CustomListContent(items: entry.items).openSections.flatMap { section in
                let heading = ListHeading.display(section.title)
                return section.items.map { ListLine(
                    id: $0.id, name: $0.name, quantity: $0.quantity, section: $0.section.isEmpty ? nil : heading
                ) }
            }
            return WatchList(
                id: entry.list.id, name: entry.list.name, icon: entry.list.kind.systemImage,
                lines: Array(open.prefix(listLineLimit))
            )
        }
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
        let name = { (id: String) in members.first { $0.id == id }?.name ?? tr("jemand", "someone") }
        if plan.driverAwayDays.contains(day), let away = plan.driverByDay[day] {
            return tr("\(data.pickupLabel) \(time) · \(name(away)) ist abwesend, noch niemand eingetragen",
                      "\(data.pickupLabel) \(time) · \(name(away)) is away, nobody entered yet")
        }
        let who = plan.driverByDay[day].map(name)
        return "\(data.pickupLabel) \(time) · \(who ?? tr("noch niemand eingetragen", "nobody entered yet"))"
    }

    private static func dayTitle(_ date: Date, calendar: Calendar) -> String {
        let formatter = DateFormatter()
        formatter.locale = LanguageManager.shared.language.locale
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = LanguageManager.shared.language == .de ? "EEEE, d. MMMM" : "EEEE, MMMM d"
        return formatter.string(from: date)
    }
}

extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
