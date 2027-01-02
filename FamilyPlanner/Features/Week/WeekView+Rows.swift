import SwiftUI

// How the rows of the week look and what they offer.

extension WeekView {
    /// The date in its own small line, below it "Heute" or the day with the weather, which so gets the whole width.
    /// Today stands with its entries on one field in the colour of today in the strip; past days step back.
    func heading(_ day: Weekday) -> some View {
        let tense = tense(of: day)
        let isToday = tense == .today
        // Grey on the field of today would be too faint to read.
        let quiet = isToday ? Theme.text : Theme.muted
        return VStack(alignment: .leading, spacing: 2) {
            Text(DayHeading.date(dayText(day)))
                .font(.app(.small, isToday ? .semibold : .regular))
                .foregroundStyle(quiet)
                .accessibilityIdentifier("date-\(day.shortName)")
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(isToday ? tr("Heute", "Today") : day.longName)
                    .font(.app(.heading, .semibold))
                    .foregroundStyle(tense.isFaded ? Theme.muted : Theme.text)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("heading-\(day.shortName)")
                Spacer(minLength: 0)
                if let forecast = weather.weather(on: dayText(day)) {
                    Text(forecast.appLine)
                        .font(.app(.small))
                        .foregroundStyle(quiet)
                        .grayscale(tense.hasColourfulWeather ? 0 : 1)
                        .minimumScaleFactor(0.8)
                        .accessibilityIdentifier("weather-line")
                }
            }
        }
        .lineLimit(1)
        .padding(.horizontal, 4)
        .padding(.top, isToday ? Space.inField : 0)
        .padding(.bottom, Space.belowHeading)
        .fieldPiece(isToday, isTop: true, isBottom: false)
        .padding(.top, Space.aboveDay - (isToday ? Space.inField : 0))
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
            let isToday = tense(of: row.day) == .today
            Text(EmptyTexts.emptyDay)
                .font(.app(.detail))
                .foregroundStyle(isToday ? Theme.text : Theme.muted)
                .padding(.horizontal, 4)
                .padding(.bottom, isToday ? Space.inField : 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fieldPiece(isToday, isTop: false, isBottom: true)
        case let .holiday(name):
            EntryRow(
                look: allDayLook(
                    name, tr("Ferien, keine Abholung", "Holiday, no pickup"), symbol: "sun.max", on: row.day
                ),
                identifier: "holiday", open: { waySheet = .pickupRules }
            )
            .dayPiece(row, tense(of: row.day))
        case let .occasion(occasion):
            let label = occasion.label(on: model.shownDate(of: row.day))
            EntryRow(
                look: allDayLook(occasion.name, label, symbol: occasion.kind.systemImage, on: row.day),
                identifier: "occasion", open: openOccasions
            )
            .dayPiece(row, tense(of: row.day))
        case let .absence(absence):
            EntryRow(
                look: allDayLook(absence.title, names(of: absence), symbol: "airplane", on: row.day),
                identifier: "absence", open: { editedAbsence = absence }
            )
            .dayPiece(row, tense(of: row.day))
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                SwipeDeleteAction { askOrDelete(.absence(absence)) }
            }
        case let .entry(entry):
            entryRow(entry, on: row.day)
                .dayPiece(row, tense(of: row.day))
                .swipeActions(edge: .trailing, allowsFullSwipe: false) { swipeActions(for: entry, on: row.day) }
                .contextMenu { shortcuts(for: entry, on: row.day) }
        }
    }

    private func tense(of day: Weekday) -> DayTense {
        DayTense(day: dayText(day), today: WeekBuilder.isoString(model.today, calendar: model.calendar))
    }

    /// Something that counts for the whole day has a symbol in the place of the time.
    private func allDayLook(_ title: String, _ detail: String, symbol: String, on day: Weekday) -> EntryLook {
        var look = EntryLook(title: title, detail: detail, symbol: symbol, showsPerson: false, wraps: true)
        look.isFaded = tense(of: day).isFaded
        return look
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
        if tense(of: day).isFaded { look.isFaded = true }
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
        Button(tr("Bearbeiten", "Edit")) { open(entry) }
        if !entry.isTask {
            Button(cancelWord(entry)) { toggleCancelled(entry, on: day) }
        }
        if let target = whatToDelete(entry) {
            Button(tr("Löschen", "Delete"), role: .destructive) { askOrDelete(target) }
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
        if absence.people.isEmpty { return tr("Ganze Familie", "Whole family") }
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

private extension View {
    /// A piece of a day's card: paler on a past day, on the coloured field today.
    func dayPiece(_ row: WeekRow, _ tense: DayTense) -> some View {
        cardPiece(isFirst: row.isFirst, isLast: row.isLast, fill: Theme.surface.opacity(tense.isFaded ? 0.5 : 1))
            .padding(.bottom, tense == .today && row.isLast ? Space.fieldEdge : 0)
            .fieldPiece(tense == .today, isTop: false, isBottom: row.isLast)
    }
}
