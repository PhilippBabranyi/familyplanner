import SwiftUI

/// Where the taps on Home lead.
struct HomeActions {
    let open: (Route) -> Void
    /// Opens a list, nil for the overview.
    let openList: (CustomList?) -> Void
    let openTask: (String) -> Void
    let openAppointment: (StoredCalendarItem) -> Void
    /// Opens today's way to school or back.
    let openWay: (DayWay) -> Void
}

/// Today on Home: what has to be decided, and what comes next. Everything on it can be tapped.
struct HomeCard: View {
    @ObservedObject var model: WeekViewModel
    let tasks: TasksViewModel
    let day: HomeDay
    let weather: DayWeather?
    /// How many entries there is room for.
    let limit: Int
    let actions: HomeActions
    /// Tasks whose circle was tapped, until they are gone.
    @State private var ticked: Set<String> = []
    /// Shown when something that was tapped here could not be saved.
    @State private var failure: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if let failure { ErrorBanner(message: failure) }
            if let question = day.questions.first { questionBlock(question) }
            if let emptyText = day.emptyText {
                Text(emptyText)
                    .font(.app(.detail))
                    .foregroundStyle(Theme.muted)
                    .padding(.bottom, 8)
                    .accessibilityIdentifier("home-empty")
            }
            if !day.entries.isEmpty { entries }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 8)
        // Only the card itself throws a shadow, not what is on it.
        .background {
            Theme.card
                .fill(Theme.surface)
                .shadow(color: Theme.shadow, radius: 12, x: 0, y: 6)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(Self.dateTitle(for: model.today))
                .font(.app(.heading, .semibold))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .accessibilityIdentifier("home-title")
            if let weather {
                Text(weather.appLine)
                    .font(.app(.small))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .accessibilityIdentifier("weather-line")
            }
        }
    }

    // MARK: Who takes the way?

    private func questionBlock(_ question: HomeQuestion) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(question.text)
                    .font(.app(.body, .semibold))
                    .foregroundStyle(Theme.text)
                    .minimumScaleFactor(0.8)
                    .accessibilityIdentifier("home-question")
                if let bring = question.bring {
                    Text(bring)
                        .font(.app(.small))
                        .foregroundStyle(Theme.text)
                        .accessibilityIdentifier("home-bring")
                }
            }
            .lineLimit(1)
            HStack(spacing: 8) {
                ForEach(model.accounts) { member in
                    Button { answer(question, with: member) } label: { personLabel(member.name) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(question.way.answer(by: member.name))
                        .accessibilityIdentifier("home-ask-\(member.name)")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Theme.butter, in: Theme.card)
    }

    private func personLabel(_ name: String) -> some View {
        HStack(spacing: 8) {
            Circle().fill(AssigneePalette.color(for: name)).frame(width: 14, height: 14)
            Text(name)
                .font(.app(.detail, .semibold))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 14)
        .frame(minWidth: 44, minHeight: 44)
        .background(Theme.surface, in: Capsule())
        .contentShape(Capsule())
    }

    private func answer(_ question: HomeQuestion, with member: Member) {
        Task {
            let saved = await model.answer(question.way, with: member)
            failure = saved ? nil : model.errorMessage
        }
    }

    // MARK: What comes next

    private var entries: some View {
        VStack(spacing: 0) {
            let shown = day.next(limit)
            ForEach(shown) { entry in
                row(entry)
                if entry.id != shown.last?.id {
                    Rectangle().fill(Theme.surfaceAlt).frame(height: 1).padding(.leading, EntryRowSize.leading)
                }
            }
        }
    }

    private func row(_ entry: DayEntry) -> some View {
        var look = EntryLook(entry)
        var tick: (() -> Void)?
        if case let .task(id) = entry.kind {
            look.isTicked = ticked.contains(id)
            tick = { finish(id) }
        }
        return EntryRow(look: look, identifier: entry.identifier, tick: tick, open: { open(entry) })
    }

    private func open(_ entry: DayEntry) {
        switch entry.kind {
        case let .task(id): actions.openTask(id)
        case let .way(way): actions.openWay(way)
        case let .appointment(id):
            if let stored = model.storedItem(id: id) { actions.openAppointment(stored) }
        }
    }

    private func finish(_ id: String) {
        guard ticked.insert(id).inserted else { return }
        Task {
            let saved = await tasks.markDone(id: id)
            failure = saved ? nil : tasks.errorMessage
            ticked.remove(id)
        }
    }
}

extension HomeCard {
    /// "Mittwoch, 23. Dezember 2026" or "Wednesday, December 23, 2026"
    static func dateTitle(for date: Date) -> String {
        let formatter = DateFormatter()
        let german = LanguageManager.shared.language == .de
        formatter.locale = LanguageManager.shared.language.locale
        formatter.dateFormat = german ? "EEEE, d. MMMM yyyy" : "EEEE, MMMM d, yyyy"
        return formatter.string(from: date)
    }
}
