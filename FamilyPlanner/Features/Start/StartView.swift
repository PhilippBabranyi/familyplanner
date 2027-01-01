import SwiftUI

/// Home: a dandelion whose seeds lead into the app and say what is new there, and a card with what is ahead today.
struct StartView: View {
    @ObservedObject var model: WeekViewModel
    @ObservedObject var tasks: TasksViewModel
    @ObservedObject var lists: ListsViewModel
    @ObservedObject var weather: WeatherModel
    @ObservedObject var occasions: OccasionsModel
    let actions: HomeActions
    /// False until the page was opened for the first time.
    @State private var wasOpened = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    struct Placement {
        let route: Route
        /// Position of the seed's center as a fraction of the space above the card.
        let x: Double
        let y: Double
        let tilt: Double
        let delay: Double
    }

    /// Spread over both sides of the flower and over the height that the card leaves free.
    static let seedSpots = [
        Placement(route: .week, x: 0.18, y: 0.19, tilt: -18, delay: 1.5),
        Placement(route: .tasks, x: 0.84, y: 0.32, tilt: 26, delay: 3),
        Placement(route: .lists, x: 0.18, y: 0.63, tilt: -30, delay: 2.6),
        Placement(route: .occasions, x: 0.79, y: 0.72, tilt: 34, delay: 2)
    ]

    /// The size the dandelion is drawn in; it shrinks if the card needs the room.
    private static let flowerSize: CGFloat = 220

    /// The destinations that have a floating seed on the dandelion.
    static var seedRoutes: [Route] { seedSpots.map(\.route) }

    /// How many entries the card shows on a screen of this height: on a small phone one less, so that the flower and
    /// its seeds keep their room.
    static func entryLimit(height: CGFloat) -> Int {
        height < 700 ? HomeDay.maxEntries - 1 : HomeDay.maxEntries
    }

    var body: some View {
        // Once a minute, so that what is over leaves the card also while the app stays open.
        TimelineView(.everyMinute) { _ in
            let day = model.homeDay(at: model.currentTime)
            GeometryReader { proxy in
                // The flower gets what the card leaves free. So the card can never lie on a seed, however full it is.
                VStack(spacing: 0) {
                    flower(day)
                    HomeCard(
                        model: model, tasks: tasks, day: day,
                        weather: weather.weather(on: WeekBuilder.isoString(model.today, calendar: model.calendar)),
                        limit: Self.entryLimit(height: proxy.size.height), actions: actions
                    )
                    .padding(.horizontal, BottomBar.margin)
                    .padding(.bottom, BottomBar.bottom + BottomBar.height + 12)
                }
                // When an entry leaves the card, the flower glides into the room that becomes free.
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: day)
            }
        }
        // Top left, mirroring the bell at the top right: switch the app language here.
        .overlay(alignment: .topLeading) {
            LanguageToggle()
                .padding(.leading, BottomBar.margin)
                .padding(.top, PageFrame.bellTop(onSubpage: false))
        }
        .onAppear {
            // The first time the app loads everything itself. Later something may have been ticked off meanwhile.
            if wasOpened { Task { await lists.loadNews() } }
            wasOpened = true
        }
    }

    private func flower(_ day: HomeDay) -> some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let size = min(Self.flowerSize, height * 0.53)
            let center = CGPoint(x: width * 0.5, y: height * 0.38)

            ZStack {
                Circle()
                    .fill(Color(hex: 0xEFE9DC))
                    .frame(width: size * 1.33, height: size * 1.33)
                    .position(center)
                Circle()
                    .fill(Theme.sageLight)
                    .frame(width: size * 1.02, height: size * 1.02)
                    .position(center)
                // The stem ends behind the card.
                stem(from: CGPoint(x: center.x, y: center.y + size * 0.44), to: height + 24)
                DandelionView()
                    .frame(width: Self.flowerSize, height: Self.flowerSize)
                    .scaleEffect(size / Self.flowerSize)
                    .position(center)
                ForEach(Self.seedSpots, id: \.route) { placement in
                    let content = seedContent(placement.route, day: day)
                    SeedLink(
                        title: content.title, news: content.news, identifier: placement.route.rawValue,
                        tilt: placement.tilt, driftDelay: placement.delay, action: content.action
                    )
                    .position(x: width * placement.x, y: height * placement.y)
                }
            }
        }
    }

    /// What a seed says and where it leads.
    private struct SeedContent {
        let title: String
        let news: String?
        let action: () -> Void
    }

    private func seedContent(_ route: Route, day: HomeDay) -> SeedContent {
        let news: String?
        switch route {
        case .week: news = HomeNews.week(day)
        case .tasks: news = HomeNews.tasks(tasks.board, me: tasks.myName)
        case .occasions: news = HomeNews.occasions(occasions.occasions, today: model.today)
        case .lists:
            let seed = HomeListSeed(lists: lists.lists, openCounts: lists.openCounts)
            return SeedContent(title: seed.title, news: seed.news) { actions.openList(seed.list) }
        case .start, .diagnosis, .notifications, .council, .more: news = nil
        }
        return SeedContent(title: route.title, news: news) { actions.open(route) }
    }

    private func stem(from start: CGPoint, to bottom: CGFloat) -> some View {
        let length = bottom - start.y
        return Path { path in
            path.move(to: start)
            path.addCurve(
                to: CGPoint(x: start.x + 1, y: bottom),
                control1: CGPoint(x: start.x - 7, y: start.y + length * 0.3),
                control2: CGPoint(x: start.x + 11, y: start.y + length * 0.7)
            )
        }
        .stroke(Theme.stem, style: StrokeStyle(lineWidth: 5, lineCap: .round))
        .accessibilityHidden(true)
    }
}
