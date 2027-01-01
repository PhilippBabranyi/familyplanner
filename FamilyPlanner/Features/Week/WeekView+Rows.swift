import SwiftUI

// How the rows of the week look and what they offer.

extension WeekView {
    /// The date in its own small line, below it "Heute" or the day with the weather, which so gets the whole width.
    /// Today's name stands in a filled capsule, like today in the strip of days, so that it is found at a glance.
    func heading(_ day: Weekday) -> some View {
        let date = model.shownDate(of: day)
        let isToday = model.calendar.isDate(date, inSameDayAs: model.today)
        return VStack(alignment: .leading, spacing: 2) {
            Text(DayHeading.date(dayText(day)))
                .font(.app(.small, isToday ? .semibold : .regular))
                .foregroundStyle(isToday ? Theme.accent : Theme.muted)
                .accessibilityIdentifier("date-\(day.shortName)")
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(isToday ? "Heute" : day.longName)
                    .font(.app(.heading, .semibold))
                    .foregroundStyle(isToday ? Theme.surface : Theme.text)
                    .padding(.horizontal, isToday ? 12 : 0)
                    .padding(.vertical, isToday ? 3 : 0)
                    .background(isToday ? Theme.accent : .clear, in: Capsule())
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("heading-\(day.shortName)")
                Spacer(minLength: 0)
                if let forecast = weather.weather(on: dayText(day)) {
                    Text(forecast.appLine)
                        .font(.app(.small))
                        .foregroundStyle(Theme.muted)
                        .minimumScaleFactor(0.8)
                        .accessibilityIdentifier("weather-line")
                }
            }
        }
        .lineLimit(1)
        .groupHeading(above: Space.aboveDay)
    }

    @ViewBuilder
    func rowView(_ row: WeekRow) -> some View {
        switch row.content {
        case .cash:
            WeekCashCard(entries: model.shownPlan.cashEntries) { entry in
                Task { _ = await model.setCashReady(entry, ready: !entry.isReady) }
            }
            .padding(.top, 8)
        case .heading:
            heading(row.day)
        case .empty:
            Text(EmptyTexts.emptyDay)
                .font(.app(.detail))
                .foregroundStyle(Theme.muted)
                .padding(.horizontal, 4)
                .padding(.bottom, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
        case let .holiday(name):
            allDayRow(name, "Ferien, keine Abholung", symbol: "sun.max", id: "holiday") { waySheet = .pickupRules }
                .cardPiece(isFirst: row.isFirst, isLast: row.isLast)
        case let .occasion(occasion):
            allDayRow(
                occasion.name, occasion.label(on: model.shownDate(of: row.day)), symbol: occasion.kind.systemImage,
                id: "occasion", open: openOccasions
            )
            .cardPiece(isFirst: row.isFirst, isLast: row.isLast)
        case let .absence(absence):
            allDayRow(absence.title, names(of: absence), symbol: "airplane", id: "absence") { editedAbsence = absence }
                .cardPiece(isFirst: row.isFirst, isLast: row.isLast)
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    SwipeDeleteAction { askOrDelete(.absence(absence)) }
                }
        case let .entry(entry):
            entryRow(entry, on: row.day)
                .cardPiece(isFirst: row.isFirst, isLast: row.isLast)
                .swipeActions(edge: .trailing, allowsFullSwipe: false) { swipeActions(for: entry, on: row.day) }
                .contextMenu { shortcuts(for: entry, on: row.day) }
        }
    }

    /// Something that counts for the whole day has a symbol in the place of the time.
    private func allDayRow(
        _ title: String, _ detail: String, symbol: String, id: String, open: @escaping () -> Void
    ) -> some View {
        EntryRow(
            look: EntryLook(title: title, detail: detail, symbol: symbol, showsPerson: false, wraps: true),
            identifier: id, open: open
        )
    }

    private func entryRow(_ entry: DayEntry, on day: Weekday) -> some View {
        EntryRow(
            look: look(of: entry, on: day), identifier: entry.identifier, tick: tick(entry), open: { open(entry) },
            accessory: {
                if entry.isOpen, case let .way(way) = entry.kind {
                    AskMenu(way: way, people: model.accounts) { member in
                        Task { _ = await model.answer(way, with: member) }
                    }
                }
            }
        )
    }

    private func look(of entry: DayEntry, on day: Weekday) -> EntryLook {
        var look = EntryLook(entry)
        look.wraps = true
        // The circle fills at once, the answer of the server comes later.
        if case let .task(id) = entry.kind, ticking.contains(id) { look.isTicked.toggle() }
        if let time = entry.time, entry.isAhead,
           let there = weather.weather(forPlace: entry.place, on: dayText(day)) {
            look.detail = [entry.detail, there.hint(at: time)].compactMap { $0 }.joined(separator: " · ")
        }
        return look
    }

    // MARK: What can be done with an entry

    /// The circle of a task ticks it off, and takes the tick away again.
    private func tick(_ entry: DayEntry) -> (() -> Void)? {
        guard case let .task(id) = entry.kind else { return nil }
        return {
            guard ticking.insert(id).inserted else { return }
            Task {
                let saved = entry.isDone ? await tasks.reopen(id: id) : await tasks.markDone(id: id)
                failure = saved ? nil : tasks.errorMessage
                ticking.remove(id)
            }
        }
    }

    @ViewBuilder
    private func swipeActions(for entry: DayEntry, on day: Weekday) -> some View {
        if let target = whatToDelete(entry) {
            SwipeDeleteAction { askOrDelete(target) }
        }
        if !entry.isTask {
            Button { toggleCancelled(entry, on: day) } label: {
                Label(cancelWord(entry), systemImage: entry.isCancelled ? "checkmark.circle" : "xmark.circle")
            }
            .tint(Theme.muted)
        }
    }

    /// The same by a long press, as a shortcut.
    @ViewBuilder
    private func shortcuts(for entry: DayEntry, on day: Weekday) -> some View {
        Button("Bearbeiten") { open(entry) }
        if !entry.isTask {
            Button(cancelWord(entry)) { toggleCancelled(entry, on: day) }
        }
        if let target = whatToDelete(entry) {
            Button("Löschen", role: .destructive) { askOrDelete(target) }
        }
    }

    private func cancelWord(_ entry: DayEntry) -> String {
        entry.isCancelled ? EntryWords.takesPlace : EntryWords.cancelled
    }

    /// Nil for a way to school: it comes from the weekly times and can only be left out on a day.
    private func whatToDelete(_ entry: DayEntry) -> WeekDeletion? {
        switch entry.kind {
        case let .appointment(id): return model.storedItem(id: id).map(WeekDeletion.appointment)
        case let .task(id): return .task(id: id, title: entry.title)
        case .way: return nil
        }
    }

    private func toggleCancelled(_ entry: DayEntry, on day: Weekday) {
        Task {
            switch entry.kind {
            case let .way(way):
                _ = await model.setCancelled(way, cancelled: !entry.isCancelled)
            case .appointment:
                guard let item = model.shownPlan.items(on: day).first(where: { $0.id == entry.id }) else { return }
                _ = await model.setCancelled(item, cancelled: !entry.isCancelled)
            case .task:
                break
            }
        }
    }

    /// The day as `yyyy-MM-dd`, for the forecast.
    private func dayText(_ day: Weekday) -> String { model.dayText(of: day, inWeek: model.shownWeekStart) }

    /// "Alex, Sam", or that the whole family is away.
    private func names(of absence: Absence) -> String {
        if absence.people.isEmpty { return "Ganze Familie" }
        return absence.people
            .compactMap { id in people.first { $0.id.caseInsensitiveCompare(id) == .orderedSame }?.name }
            .sorted().joined(separator: ", ")
    }
}

/// "Wer holt ab?" right in the line: a tap shows the people, the next one decides.
struct AskMenu: View {
    let way: DayWay
    let people: [Member]
    let choose: (Member) -> Void

    var body: some View {
        Menu {
            ForEach(people) { member in
                Button(member.name) { choose(member) }
            }
        } label: {
            Text(way.question)
                .font(.app(.small, .semibold))
                .foregroundStyle(Theme.badge)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(Theme.badgeLight, in: Capsule())
                .contentShape(Capsule())
        }
        .fixedSize()
        .accessibilityIdentifier("ask-\(way.id)")
    }
}
