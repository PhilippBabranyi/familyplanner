import SwiftUI
import UserNotifications

struct RootView: View {
    @ObservedObject var auth: AuthModel
    let dataSource: FamilyDataSource
    /// The demo (previews and UI tests) has invented contacts; the real app reads the contacts app on request.
    private var contacts: ContactBirthdayProviding {
        dataSource is DemoDataSource ? DemoContacts() : SystemContacts()
    }
    @StateObject private var tasks: TasksViewModel
    @StateObject private var lists: ListsViewModel
    @StateObject private var week: WeekViewModel
    @StateObject private var inbox: InboxViewModel
    @StateObject private var weather: WeatherModel
    @StateObject private var occasions: OccasionsModel
    @StateObject private var digest: DigestWatch
    @State private var route: Route = .start
    @State private var showSuggestions = false
    @State private var taskEditor: TaskEditorTarget?
    @State private var itemEditor: ItemEditorTarget?
    @Environment(\.scenePhase) private var scenePhase

    init(auth: AuthModel, dataSource: FamilyDataSource, now: Date = Date()) {
        self.auth = auth
        self.dataSource = dataSource
        let tasksModel = TasksViewModel(source: dataSource)
        _tasks = StateObject(wrappedValue: tasksModel)
        let listsModel = ListsViewModel(source: dataSource)
        _lists = StateObject(wrappedValue: listsModel)
        let weekModel = WeekViewModel(
            source: dataSource, now: now, clock: dataSource is DemoDataSource ? nil : { Date() }
        )
        // The demo (previews and UI tests) never sets real alarms and never talks to a watch.
        if !(dataSource is DemoDataSource) {
            BackgroundRefresh.attachSync(to: weekModel, source: dataSource)
            // What is ticked or added in a list changes the lists on the watch.
            listsModel.afterChange = { [weak weekModel] in await weekModel?.load() }
        }
        // A task saved or deleted in the task list shows up in the week and sets its alarm right away.
        tasksModel.afterChange = { [weak weekModel] in await weekModel?.load() }
        // A tap on the watch finishes the task here; dictated text becomes a suggestion. The connection keeps every
        // command in the queue first; if it cannot be done now (not signed in, no network), it is tried again later.
        let badge = UNUserNotificationCenter.current()
        let inboxModel = InboxViewModel(source: dataSource, badge: badge)
        WatchConnection.shared.onCommand = { [weak tasksModel, weak listsModel] _ in
            let handler = WatchCommandHandler(tasks: tasksModel, inbox: inboxModel, lists: listsModel)
            await WatchCommandQueue().drain { await handler.perform($0) }
        }
        _week = StateObject(wrappedValue: weekModel)
        _inbox = StateObject(wrappedValue: inboxModel)
        // The demo (previews and UI tests) has fixed weather instead of asking the internet.
        let provider: WeatherProviding = dataSource is DemoDataSource ? DemoWeather() : OpenMeteoWeather()
        _weather = StateObject(wrappedValue: WeatherModel(source: dataSource, provider: provider))
        _occasions = StateObject(wrappedValue: OccasionsModel(source: dataSource))
        _digest = StateObject(wrappedValue: DigestWatch(source: dataSource))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.background.ignoresSafeArea()
            switch auth.state {
            case .checking:
                ProgressView().tint(Theme.accent)
            case .signedOut:
                LoginView(auth: auth)
            case .signedIn:
                signedInContent
            }
        }
        .sheet(
            item: $taskEditor,
            onDismiss: { Task { await week.load() } },
            content: { TaskFormSheet(model: tasks, target: $0) }
        )
        .sheet(item: $itemEditor) { ItemFormSheet(model: week, target: $0) }
        .task { await auth.start() }
        .onChange(of: auth.state) { _, _ in route = .start }
        // Once per sign-in (not once per screen): load the bell and ask for push.
        .task(id: auth.state) {
            guard auth.state == .signedIn else { return }
            // First what the phone kept from last time, so that nothing jumps when the real answers arrive.
            await week.loadFromCache()
            await tasks.loadFromCache()
            await occasions.loadFromCache()
            await weather.loadFromCache(today: week.today)
            async let freshTasks: Void = tasks.load()
            await week.load()
            await freshTasks
            await occasions.load()
            await inbox.load()
            await inbox.processShared()
            let handler = WatchCommandHandler(tasks: tasks, inbox: inbox, lists: lists)
            await WatchCommandQueue().drain { await handler.perform($0) }
            await PushPermission.request()
            openSuggestionsIfRequested()
            openDayIfRequested()
            await AutoBackup.standard().runIfDue(source: dataSource)
            await digest.check()
        }
        // The weather is loaded for every new day and after signing in; a failure only means no weather.
        .task(id: "\(auth.state == .signedIn)-\(week.today)") {
            guard auth.state == .signedIn else { return }
            await weather.load(today: week.today)
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active, auth.state == .signedIn else { return }
            // Coming back to the app: show what the family entered in the meantime.
            Task {
                // What the watch asked for while the app was closed is done first, so that the bell is up to date.
                let handler = WatchCommandHandler(tasks: tasks, inbox: inbox, lists: lists)
                await WatchCommandQueue().drain { await handler.perform($0) }
                await week.load()
                await weather.load(today: week.today)
                await tasks.load()
                await occasions.load()
                await inbox.load()
                await inbox.processShared()
                await AutoBackup.standard().runIfDue(source: dataSource)
                await digest.check()
            }
            openSuggestionsIfRequested()
        }
        .onReceive(NotificationCenter.default.publisher(for: .pushTokenReceived)) { note in
            guard let token = note.object as? String else { return }
            Task { await inbox.registerDevice(token: token) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .openDay)) { _ in
            if auth.state == .signedIn { openDayIfRequested() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .openSuggestions)) { _ in
            if auth.state == .signedIn { openSuggestionsIfRequested() }
        }
        .sheet(isPresented: $showSuggestions) {
            SuggestionsSheet(inbox: inbox, tasks: tasks, week: week)
        }
    }

    @ViewBuilder
    private var signedInContent: some View {
        content
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(spacing: 4) {
                    if route != .start { topBar }
                    OfflineBanner()
                    DigestBanner(watch: digest) { route = .diagnosis }
                }
            }
            .overlay(alignment: .topTrailing) {
                // The start screen has no top bar, but the bell must be reachable from there too.
                if route == .start { bell.padding(.horizontal, 20).padding(.top, 4) }
            }
        // To the right of the menu there is always room for the plus, which every page draws itself.
        FloatingTabBar(selection: $route)
            .padding(.leading, BottomBar.margin)
            .padding(.trailing, BottomBar.margin + BottomBar.height + BottomBar.gap)
            .padding(.bottom, BottomBar.bottom)
    }

    private var bell: some View {
        BellButton(count: inbox.count + week.openPickups().count) { showSuggestions = true }
    }

    /// A tap on a digest notification opens the week view on the day the message is about.
    private func openDayIfRequested() {
        guard let text = PushState.openDayRequested else { return }
        PushState.openDayRequested = nil
        guard let date = FormDates.date(fromISO: text) else { return }
        route = .week
        week.focus(on: date)
    }

    private func openSuggestionsIfRequested() {
        guard PushState.openSuggestionsRequested else { return }
        PushState.openSuggestionsRequested = false
        showSuggestions = true
    }

    /// A task shown in the week was tapped: load the tasks (they may not be loaded yet) and open its form.
    private func openTask(id: String) {
        Task {
            await tasks.load()
            guard let task = tasks.board.tasks.first(where: { $0.id == id }) else { return }
            taskEditor = TaskEditorTarget(task: task)
        }
    }

    private func addTask() { taskEditor = TaskEditorTarget(task: nil) }

    /// The plus menu of the pages that have no day of their own.
    private var addMenuForToday: AddMenu {
        AddMenu(
            date: week.today,
            addAppointment: { itemEditor = ItemEditorTarget(item: nil, defaultDate: week.today) },
            addTask: addTask
        )
    }

    /// The bell, always visible at the top right. The way back to the start screen is the dandelion in the menu.
    private var topBar: some View {
        HStack {
            Spacer()
            bell
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
    }

    @ViewBuilder
    private var content: some View {
        screen.background(alignment: .bottomTrailing) {
            if route != .start { DandelionWatermark() }
        }
    }

    @ViewBuilder
    private var screen: some View {
        switch route {
        case .start:
            StartView(model: week, weather: weather, occasions: occasions) { route = $0 }
                .addChoice(model: week, menu: addMenuForToday)
        case .week:
            WeekView(model: week, weather: weather, occasions: occasions, openTask: openTask, addTask: addTask)
        case .tasks:
            TasksView(model: tasks)
        case .lists:
            ListsView(model: lists)
        case .more:
            MoreView(source: dataSource, open: { route = $0 }, signOut: { Task { await auth.signOut() } })
                .addChoice(model: week, menu: addMenuForToday)
        case .occasions:
            OccasionsView(model: occasions, contacts: contacts, back: { route = .more })
        case .notifications:
            NotificationsView(source: dataSource, back: { route = .more })
                .addChoice(model: week, menu: addMenuForToday)
        case .diagnosis:
            DiagnosisView(source: dataSource, lastSync: { week.lastLoadedAt }, back: { route = .more })
                .addChoice(model: week, menu: addMenuForToday)
        }
    }
}
