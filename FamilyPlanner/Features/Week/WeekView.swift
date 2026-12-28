import SwiftUI

/// Week overview: pick a day, see pickup time and items.
struct WeekView: View {
    @ObservedObject var model: WeekViewModel
    @ObservedObject var weather: WeatherModel
    @ObservedObject var occasions: OccasionsModel
    /// Opens the form of a task that is shown in the week.
    var openTask: (String) -> Void = { _ in }
    @State private var selectedDay: Weekday?
    @State private var editor: ItemEditorTarget?
    @State private var showsPickups = false
    @State private var showsDropoffs = false
    @State private var deleting: StoredCalendarItem?

    /// In the current week the selected day defaults to today, in any other week to Monday.
    private var day: Weekday { selectedDay ?? (model.isShowingCurrentWeek ? model.todayWeekday : .monday) }
    private var plan: WeekPlan { model.shownPlan }

    var body: some View {
        List {
            VStack(alignment: .leading, spacing: 14) {
                header
                if let message = model.errorMessage {
                    ErrorBanner(message: message)
                }
                if let notice = model.savedNotice {
                    NoticeBanner(message: notice)
                }
                weekNavigator
                if !plan.cashEntries.isEmpty {
                    WeekCashCard(entries: plan.cashEntries) { entry in
                        Task { _ = await model.setCashReady(entry, ready: !entry.isReady) }
                    }
                }
                dayPicker
                ForEach(model.children) { child in
                    let dropoffPlan = model.shownDropoffPlan(for: child.id)
                    if dropoffPlan.pickupTime(on: day) != nil || dropoffPlan.overrideByDay[day] != nil {
                        DropoffCard(model: model, day: day, child: child)
                    }
                }
                ForEach(model.children) { child in
                    let childPlan = model.shownWeekPlan(for: child.id)
                    if childPlan.pickupTime(on: day) != nil || childPlan.overrideByDay[day] != nil {
                        PickupCard(model: model, day: day, child: child)
                    }
                }
                ForEach(OccasionPlan.on(model.shownDate(of: day), occasions.occasions)) { occasion in
                    OccasionCard(occasion: occasion, day: model.shownDate(of: day))
                }
                if let forecast = weather.weather(on: dayText(day)) {
                    WeatherCard(weather: forecast)
                }
                DayChips(model: model, plan: plan, day: day)
                if plan.items(on: day).isEmpty && !model.hasPickup(on: day) && !model.hasDropoff(on: day)
                    && plan.holidays[day] == nil {
                    EmptyDayText()
                }
            }
            .listCard(top: 24)
            // Changing the day by swiping sideways works on this block only; the entries below belong to the list,
            // where a swipe to the left uncovers Löschen and everything else is plain scrolling.
            .simultaneousGesture(daySwipe)

            ForEach(plan.items(on: day)) { item in
                WeekItemRow(
                    item: item,
                    placeWeather: weather.weather(forPlace: item.place, on: item.dayText ?? dayText(day)),
                    isPast: item.isPast(on: item.dayText ?? dayText(day), now: Date(), calendar: model.calendar)
                )
                    .contentShape(Rectangle())
                    .onTapGesture { edit(item) }
                    .listCard()
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        if item.taskId == nil {
                            SwipeDeleteAction { askToDelete(item) }
                        }
                    }
                    .contextMenu {
                        Button("Bearbeiten") { edit(item) }
                        if item.taskId == nil, item.sourceId != nil {
                            Button(item.cancelled ? "Findet doch statt" : "Ausgefallen") {
                                Task { _ = await model.setCancelled(item, cancelled: !item.cancelled) }
                            }
                        }
                        if item.taskId == nil {
                            Button("Löschen", role: .destructive) { askToDelete(item) }
                        }
                    }
            }
            listEnd()
        }
        .screenList()
        .onAppear { if let focused = model.takeFocusedDay() { selectedDay = focused } }
        .onChange(of: model.focusedDay) { _, requested in
            if requested != nil { selectedDay = model.takeFocusedDay() }
        }
        .task(id: placesToLookUp) {
            for place in placesToLookUp { await weather.prepare(place: place, today: model.today) }
        }
        .sensoryFeedback(.success, trigger: model.savedNotice) { _, notice in notice != nil }
        .refreshable { await model.load() }
        .task { await model.load() }
        .accessibilityIdentifier("screen-week")
        .addChoice(model: model, date: model.shownDate(of: day)) {
            editor = ItemEditorTarget(item: nil, defaultDate: model.shownDate(of: day))
        }
        .confirmDelete(
            $deleting,
            title: deleting?.isSeries == true ? "Ganze Serie löschen?" : "Termin löschen?",
            name: { $0.title },
            onDelete: { stored in Task { _ = await model.deleteItem(id: stored.id) } }
        )
        .undoBar(
            model.undoOffer,
            onUndo: { Task { _ = await model.undoDelete() } },
            onDismiss: { model.dismissUndo() }
        )
        .sheet(item: $editor) { target in
            ItemFormSheet(model: model, target: target)
        }
        .sheet(isPresented: $showsPickups) {
            PickupSheet(model: model)
        }
        .sheet(isPresented: $showsDropoffs) {
            DropoffSheet(model: model)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(rangeTitle)
                .font(.system(size: 12, weight: .semibold))
                .tracking(1.2)
                .foregroundStyle(Theme.muted)
            HStack(alignment: .firstTextBaseline) {
                Text(weekTitle)
                    .font(Theme.display(36))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 8)
                Button { showsDropoffs = true } label: {
                    Image(systemName: "figure.walk")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .frame(width: 40, height: 40)
                        .background(Theme.surface, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Wegbringen")
                .accessibilityIdentifier("open-dropoffs")
                Button { showsPickups = true } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .frame(width: 40, height: 40)
                        .background(Theme.surface, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Pickup und Ferien")
                .accessibilityIdentifier("open-pickups")
            }
        }
    }

    /// Only a clearly horizontal swipe changes the day; vertical scrolling is left alone.
    private var daySwipe: some Gesture {
        DragGesture(minimumDistance: 40).onEnded { drag in
            guard abs(drag.translation.width) > 2 * abs(drag.translation.height) else { return }
            selectedDay = model.moveDay(from: day, by: drag.translation.width < 0 ? 1 : -1)
        }
    }

    private func askToDelete(_ item: WeekItem) {
        guard let sourceId = item.sourceId else { return }
        deleting = model.storedItem(id: sourceId)
    }

    private func edit(_ item: WeekItem) {
        if let taskId = item.taskId {
            openTask(taskId)
            return
        }
        guard let sourceId = item.sourceId, let stored = model.storedItem(id: sourceId) else { return }
        editor = ItemEditorTarget(item: stored, defaultDate: model.shownDate(of: day))
    }

    /// Buttons for the previous and the next week, a jump to today and a date picker to go to any week.
    private var weekNavigator: some View {
        HStack(spacing: 8) {
            navButton("chevron.left", label: "Vorherige Woche", id: "week-previous") {
                selectedDay = nil
                model.showWeek(offsetBy: -1)
            }
            Button {
                selectedDay = nil
                model.showCurrentWeek()
            } label: {
                Text("Heute")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .padding(.horizontal, 14)
                    .frame(height: 38)
                    .background(Theme.surface, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(model.isShowingCurrentWeek)
            .opacity(model.isShowingCurrentWeek ? 0.5 : 1)
            .accessibilityIdentifier("week-today")
            navButton("chevron.right", label: "Nächste Woche", id: "week-next") {
                selectedDay = nil
                model.showWeek(offsetBy: 1)
            }
            Spacer()
            jumpToDate
        }
    }

    private func navButton(_ symbol: String, label: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.text)
                .frame(width: 38, height: 38)
                .background(Theme.surface, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    private var dayPicker: some View {
        HStack(spacing: 6) {
            ForEach(Weekday.allCases) { weekday in
                let isSelected = weekday == day
                let isToday = model.calendar.isDate(model.shownDate(of: weekday), inSameDayAs: model.today)
                Button {
                    selectedDay = weekday
                } label: {
                    VStack(spacing: 2) {
                        Text(weekday.shortName)
                            .font(.system(size: 12, weight: .semibold))
                        Text("\(model.shownDayNumber(weekday))")
                            .font(Theme.display(19))
                        Circle()
                            .fill(dotColor(on: weekday))
                            .frame(width: 6, height: 6)
                    }
                    .foregroundStyle(isSelected ? Theme.surface : Theme.text)
                    .frame(maxWidth: .infinity, minHeight: 66)
                    .background(isSelected ? Theme.accent : (isToday ? Theme.butter : Theme.surface), in: Capsule())
                    .overlay { if isToday && isSelected { Capsule().stroke(Theme.butter, lineWidth: 3) } }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(weekday.longName)
                .accessibilityIdentifier("day-\(weekday.shortName)")
            }
        }
    }

    /// Red: nobody picks up yet. Orange: changed for this day only. Otherwise the colour of the person.
    private func dotColor(on weekday: Weekday) -> Color {
        switch model.shownDot(on: weekday) {
        case let (mark, driver)?:
            switch mark {
            case .open: Theme.pickupOpen
            case .changed: Theme.pickupChanged
            case .assigned: AssigneePalette.color(for: driver)
            }
        case nil: Color.clear
        }
    }
}

extension WeekView {
    /// The shown date as a small serif chip. The system date picker lies invisibly on top and opens on a tap.
    var jumpToDate: some View {
        // The size comes from the text alone: the invisible date picker lies on top of it and must not change the
        // size when it has drawn itself (that made the chip jump a few pixels after loading).
        Text(germanDate(model.shownDate(of: day)))
            .font(.system(size: 14, weight: .semibold, design: .serif))
            .monospacedDigit()
            .foregroundStyle(Theme.text)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Theme.surface, in: Capsule())
            .overlay {
                DatePicker(
                    "Zu Datum springen",
                    selection: Binding(
                        get: { model.shownDate(of: day) },
                        set: { date in
                            model.showWeek(containing: date)
                            selectedDay = WeekBuilder.weekday(of: date, calendar: WeekBuilder.calendar())
                        }
                    ),
                    displayedComponents: .date
                )
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "de_DE"))
                .colorMultiply(.clear)
                .accessibilityIdentifier("week-jump")
            }
            .fixedSize()
    }

    /// "23. Dez. 2026"
    func germanDate(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).year().locale(Locale(identifier: "de_DE")))
    }

    var rangeTitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "d. MMMM"
        let calendar = WeekBuilder.calendar()
        let first = calendar.component(.day, from: model.shownWeekStart)
        let last = formatter.string(from: model.shownDate(of: .sunday))
        return "\(first).–\(last)".uppercased()
    }

    var weekTitle: String {
        switch model.shownWeekOffset {
        case 0: return "Diese Woche"
        case 1: return "Nächste Woche"
        case -1: return "Letzte Woche"
        default: return "Woche \(WeekBuilder.calendar().component(.weekOfYear, from: model.shownWeekStart))"
        }
    }

    /// The day as `yyyy-MM-dd`, for the forecast.
    func dayText(_ weekday: Weekday) -> String {
        WeekBuilder.isoString(model.shownDate(of: weekday), calendar: model.calendar)
    }

    /// The places of the appointments of the shown week, each once.
    var placesToLookUp: [String] {
        var seen: Set<String> = []
        return Weekday.allCases.flatMap { plan.items(on: $0) }.compactMap(\.place).filter { seen.insert($0).inserted }
    }
}

/// What the item form is opened for: an existing item, or nothing for a new one.
struct AbsenceTarget: Identifiable {
    let date: Date
    var id: Date { date }
}

struct ItemEditorTarget: Identifiable {
    let id = UUID()
    let item: StoredCalendarItem?
    let defaultDate: Date
}

/// Loads the family members, then shows the item form.
struct ItemFormSheet: View {
    @ObservedObject var model: WeekViewModel
    let target: ItemEditorTarget
    @State private var members: [Member] = []

    var body: some View {
        CalendarItemFormView(
            existing: target.item,
            defaultDate: target.defaultDate,
            members: members,
            onSave: { await model.save($0) },
            onDelete: { await model.deleteItem(id: $0) }
        )
        .task { members = await model.members() }
    }
}
