import SwiftUI

/// The week as one list from Monday to Sunday. The strip of days stays at the top and jumps to a day.
struct WeekView: View {
    @ObservedObject var model: WeekViewModel
    @ObservedObject var tasks: TasksViewModel
    @ObservedObject var weather: WeatherModel
    @ObservedObject var occasions: OccasionsModel
    /// Opens the form of a task that is shown in the week.
    let openTask: (String) -> Void
    let openOccasions: () -> Void

    /// The day that was tapped in the strip. As soon as the finger scrolls, the list decides which day is marked.
    @State private var picked: Weekday?
    /// The day the list shows at its top.
    @State private var topDay: Weekday?
    @State private var tracker = Tracker()
    @State private var jump: Jump?
    /// False until the list has been brought to today for the first time.
    @State private var isPlaced = false
    @State private var editor: ItemEditorTarget?
    // Used by the rows in WeekView+Rows.swift.
    @State var waySheet: WaySheet?
    @State var editedAbsence: Absence?
    @State var deletion: WeekDeletion?
    /// Tasks whose circle was tapped, until the week knows it.
    @State var ticking: Set<String> = []
    /// Shown when a task could not be ticked off.
    @State var failure: String?
    @State var people: [Member] = []

    /// A request to scroll. The number makes two requests for the same day different.
    private struct Jump: Equatable {
        let target: String
        let number: Int
        let isAnimated: Bool
    }

    /// Where the headings are. A class, so that scrolling does not draw the page anew with every step; only a new day
    /// at the top does.
    private final class Tracker {
        var place = WeekPlace()
        var listTop: Double = 0
        var listBottom: Double = 0
    }

    /// The page begins with today, any other week with its Monday.
    private var startDay: Weekday { model.isShowingCurrentWeek ? model.todayWeekday : .monday }
    /// The day that is marked in the strip.
    private var shownDay: Weekday { picked ?? topDay ?? startDay }

    private var content: WeekContent {
        var content = WeekContent(
            entries: model.entries(ofWeek: model.shownWeekStart, at: model.currentTime), plan: model.shownPlan,
            startDay: startDay
        )
        for day in Weekday.allCases {
            content.occasions[day] = OccasionPlan.on(model.shownDate(of: day), occasions.occasions)
        }
        return content
    }

    /// The header and the list, and everything that brings the list to a day.
    private var page: some View {
        let content = self.content
        return ScrollViewReader { proxy in
            VStack(spacing: 0) {
                WeekHeader(
                    model: model,
                    marks: content.marks(
                        today: model.isShowingCurrentWeek ? model.todayWeekday : nil,
                        number: { model.shownDayNumber($0) }
                    ),
                    selected: shownDay, message: model.errorMessage ?? failure, pick: { go(to: $0) },
                    turn: { turn(by: $0) }, openSheet: { waySheet = $0 }
                )
                list(content.rows)
            }
            .onChange(of: jump) { _, jump in
                guard let jump else { return }
                withAnimation(jump.isAnimated ? .default : nil) { proxy.scrollTo(jump.target, anchor: .top) }
            }
        }
        .onAppear(perform: placeOnce)
        .task {
            await model.load()
            // The first answer can bring entries above today, which push it down.
            if !isPlaced, let day = picked { go(to: day, animated: false) }
            isPlaced = true
            people = await model.members()
        }
        .task(id: placesToLookUp) {
            for place in placesToLookUp { await weather.prepare(place: place, today: model.today) }
        }
        // Where the page was left stays while other pages are open, but not until tomorrow.
        .onChange(of: model.today) { _, _ in go(to: startDay, animated: false) }
        .onChange(of: model.focusedDay) { _, requested in
            if requested != nil, let day = model.takeFocusedDay() { go(to: day) }
        }
    }

    var body: some View {
        page
            .sensoryFeedback(.success, trigger: model.savedNotice) { _, notice in notice != nil }
            .onChange(of: model.shownDate(of: shownDay), initial: true) { _, date in model.shownDay = date }
            .sheet(item: $editor) { ItemFormSheet(model: model, target: $0) }
            .sheet(item: $editedAbsence) { absence in
                AbsenceFormSheet(
                    model: model, defaultDate: FormDates.date(fromISO: absence.startsOn) ?? Date(), existing: absence
                )
            }
            .waySheets($waySheet, model: model)
    }

    private func list(_ rows: [WeekRow]) -> some View {
        List {
            ForEach(rows) { row in
                if row.content == .heading {
                    heading(row.day)
                        .onGeometryChange(for: Double.self) { Double($0.frame(in: .global).minY) } action: { top in
                            tracker.place.heading(of: row.day, isAt: top - tracker.listTop)
                            follow()
                        }
                        .onDisappear {
                            tracker.place.headingLeft(row.day)
                            follow()
                        }
                        .listCard()
                } else {
                    rowView(row).listCard()
                }
            }
            listEnd()
                .onGeometryChange(for: Double.self) { Double($0.frame(in: .global).minY) } action: { top in
                    tracker.place.listEnd(isVisible: top < tracker.listBottom - 20)
                    follow()
                }
                .onDisappear {
                    tracker.place.listEnd(isVisible: false)
                    follow()
                }
        }
        .screenList(spacing: 0)
        .onScrollByHand {
            // The list takes over with the day that was marked, so that the first touch does not move the mark.
            if let picked { topDay = picked }
            picked = nil
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
            tracker.listTop = Double(frame.minY)
            tracker.listBottom = Double(frame.maxY)
        }
        .refreshable { await model.load() }
        .accessibilityIdentifier("screen-week")
        .confirmDelete(
            $deletion, title: deletion?.question ?? "", name: { $0.name }, onDelete: { delete($0) }
        )
    }

    // MARK: Where the list is

    private func placeOnce() {
        if let focused = model.takeFocusedDay() {
            isPlaced = true
            go(to: focused, animated: false)
        } else if !isPlaced {
            go(to: startDay, animated: false)
        }
    }

    private func go(to day: Weekday, animated: Bool = true) {
        picked = day
        jump = Jump(target: content.target(day), number: (jump?.number ?? 0) + 1, isAnimated: animated)
    }

    private func turn(by weeks: Int) {
        model.showWeek(offsetBy: weeks)
        go(to: startDay, animated: false)
    }

    private func follow() {
        if let day = tracker.place.day(keeping: picked ?? topDay), day != topDay { topDay = day }
    }

    // MARK: What a tap does

    func open(_ entry: DayEntry) {
        switch entry.kind {
        case let .task(id): openTask(id)
        case let .way(way): waySheet = .day(way)
        case let .appointment(id):
            guard let stored = model.storedItem(id: id) else { return }
            editor = ItemEditorTarget(item: stored, defaultDate: model.today)
        }
    }

    /// One entry goes at once, because it can be taken back. The question comes only where more is at stake.
    func askOrDelete(_ target: WeekDeletion) {
        if target.needsQuestion { deletion = target } else { delete(target) }
    }

    private func delete(_ deletion: WeekDeletion) {
        Task {
            switch deletion {
            case let .appointment(stored): _ = await model.deleteItem(id: stored.id)
            case let .task(id, _): _ = await tasks.delete(id: id)
            case let .absence(absence): _ = await model.deleteAbsence(id: absence.id)
            }
        }
    }

    /// The places of the appointments of the shown week, each once.
    private var placesToLookUp: [String] {
        var seen: Set<String> = []
        return Weekday.allCases.flatMap { model.shownPlan.items(on: $0) }.compactMap(\.place)
            .filter { seen.insert($0).inserted }
    }
}

/// What the red button of a row deletes.
enum WeekDeletion {
    case appointment(StoredCalendarItem)
    case task(id: String, title: String)
    case absence(Absence)

    /// A series is more than the day it was swiped away on, and a time away cannot be taken back.
    var needsQuestion: Bool {
        switch self {
        case let .appointment(stored): return stored.isSeries
        case .task: return false
        case .absence: return true
        }
    }

    var question: String {
        if case .absence = self { return tr("Abwesenheit löschen?", "Delete absence?") }
        return tr("Ganze Serie löschen?", "Delete whole series?")
    }

    var name: String {
        switch self {
        case let .appointment(stored): return stored.title
        case let .task(_, title): return title
        case let .absence(absence): return absence.title
        }
    }
}

extension View {
    /// Runs when the finger scrolls, not when the app does. Before iOS 18 the system does not tell the difference;
    /// there the strip keeps the day that was tapped.
    @ViewBuilder
    func onScrollByHand(_ action: @escaping () -> Void) -> some View {
        if #available(iOS 18.0, *) {
            onScrollPhaseChange { _, phase in
                if phase == .interacting { action() }
            }
        } else {
            self
        }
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
            today: model.today,
            members: members,
            onSave: { await model.save($0) },
            onDelete: { await model.deleteItem(id: $0) }
        )
        .task { members = await model.members() }
    }
}
