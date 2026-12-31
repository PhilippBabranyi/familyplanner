import SwiftUI

/// The pages behind the menu. The system's own containers hold them (`TabView`, `NavigationStack`): they remember what
/// is open, picked and scrolled on every page and bring the way back, including the swipe from the edge. Only the bar
/// at the bottom is drawn by us (`FloatingTabBar`), so the one of the system is hidden.
struct MainPages: View {
    @Binding var navigation: AppNavigation
    @ObservedObject var tasks: TasksViewModel
    @ObservedObject var lists: ListsViewModel
    @ObservedObject var week: WeekViewModel
    @ObservedObject var weather: WeatherModel
    @ObservedObject var occasions: OccasionsModel
    let digest: DigestWatch
    let source: FamilyDataSource
    let contacts: ContactBirthdayProviding
    let openTask: (String) -> Void
    let openAppointment: (StoredCalendarItem) -> Void
    let signOut: () -> Void
    /// Today's way to school or back, opened from Home.
    @State private var waySheet: WaySheet?

    var body: some View {
        TabView(selection: $navigation.tab) {
            StartView(
                model: week, tasks: tasks, lists: lists, weather: weather, occasions: occasions, actions: homeActions
            )
                .waySheets($waySheet, model: week)
                .modifier(pageFrame(.start))
                .tag(Route.start)
            WeekView(
                model: week, tasks: tasks, weather: weather, occasions: occasions, openTask: openTask,
                openOccasions: { navigation.open(.occasions) }
            )
                .modifier(pageFrame(.page))
                .tag(Route.week)
            TasksView(model: tasks, today: FormDates.iso(week.today))
                .modifier(pageFrame(.page))
                .tag(Route.tasks)
            listPages.tag(Route.lists)
            morePages.tag(Route.more)
        }
    }

    private var listPages: some View {
        NavigationStack(path: $navigation.listPath) {
            ListsView(model: lists, open: openList)
                .modifier(pageFrame(.page))
                .navigationTitle(Route.lists.title)
                .navigationDestination(for: CustomList.self) { list in
                    ListDetailView(model: lists, list: list, open: openList) { navigation.listPath = [] }
                        // Home can open another list than the one that is open: that is a new page, not the old one.
                        .id(list.id)
                        .modifier(pageFrame(.subpage))
                }
        }
    }

    private var morePages: some View {
        NavigationStack(path: $navigation.morePath) {
            MoreView(source: source, open: { navigation.open($0) }, signOut: signOut)
                .modifier(pageFrame(.page))
                .navigationTitle(Route.more.title)
                .navigationDestination(for: Route.self) { route in
                    pageUnderMore(route).modifier(pageFrame(.subpage))
                }
        }
    }

    @ViewBuilder
    private func pageUnderMore(_ route: Route) -> some View {
        switch route {
        case .occasions:
            OccasionsView(model: occasions, contacts: contacts)
        case .council:
            FamilyCouncilView(
                source: source, week: week, tasks: tasks, occasions: occasions, open: { navigation.open($0) }
            )
        case .notifications:
            NotificationsView(source: source)
        case .diagnosis:
            DiagnosisView(source: source) { week.lastLoadedAt }
        case .start, .week, .tasks, .lists, .more:
            // These have their own place in the menu and never open under "Mehr".
            EmptyView()
        }
    }

    private var homeActions: HomeActions {
        HomeActions(
            open: { navigation.open($0) },
            openList: { list in
                navigation.open(.lists)
                if let list { openList(list) } else { navigation.listPath = [] }
            },
            openTask: openTask,
            openAppointment: openAppointment,
            openWay: { waySheet = .day($0) }
        )
    }

    private func openList(_ list: CustomList) {
        lists.startShowing(list)
        navigation.listPath = [list]
    }

    private func pageFrame(_ kind: PageFrame.Kind) -> PageFrame {
        PageFrame(kind: kind, digest: digest) { navigation.open(.diagnosis) }
    }
}

/// What all pages have in common: the quiet background and, at the top, the notices.
struct PageFrame: ViewModifier {
    enum Kind {
        /// The dandelion fills the screen, the bell floats above it.
        case start
        /// A page of the menu: its name is on the level of the bell (`PageTitle`).
        case page
        /// A page on top of another one: it has the system's bar with the way back, and the bell is beside that.
        case subpage
    }

    /// Room for the bell beside the name of a page, with a gap in front of it.
    static let bellRoom: CGFloat = 56
    /// Where the bell begins. On a page of the menu it is on the level of the name. On top of another page the system
    /// places the arrow back, which is a little smaller than the bell and stands at the very top.
    static func bellTop(onSubpage: Bool) -> CGFloat { onSubpage ? -2 : Space.top - 2 }

    let kind: Kind
    let digest: DigestWatch
    let openDiagnosis: () -> Void

    private var systemBar: Visibility { kind == .subpage ? .visible : .hidden }

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(spacing: 4) {
                    OfflineBanner()
                    DigestBanner(watch: digest, open: openDiagnosis)
                }
                .frame(maxWidth: .infinity)
                // A notice stands beside the bell, never under it.
                .padding(.horizontal, kind == .subpage ? 0 : Self.bellRoom + BottomBar.margin)
                .padding(.top, kind == .page ? Space.top : 0)
            }
            .background(alignment: .bottomTrailing) {
                if kind != .start { DandelionWatermark() }
            }
            // Also behind the keyboard, whose round corners show what is below.
            .background { Theme.background.ignoresSafeArea() }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(systemBar, for: .navigationBar)
            .toolbar(.hidden, for: .tabBar)
    }
}
