import SwiftUI
import UserNotifications

struct RootView: View {
    @ObservedObject var auth: AuthModel
    let dataSource: FamilyDataSource
    @StateObject private var tasks: TasksViewModel
    @StateObject private var shopping: ShoppingViewModel
    @StateObject private var lists: ListsViewModel
    @StateObject private var week: WeekViewModel
    @StateObject private var inbox: InboxViewModel
    @StateObject private var digest: DigestWatch
    @State private var route: Route = .start
    @State private var showSuggestions = false
    @State private var showAsk = false
    @State private var taskEditor: TaskEditorTarget?
    @Environment(\.scenePhase) private var scenePhase

    init(auth: AuthModel, dataSource: FamilyDataSource, now: Date = Date()) {
        self.auth = auth
        self.dataSource = dataSource
        let tasksModel = TasksViewModel(source: dataSource)
        _tasks = StateObject(wrappedValue: tasksModel)
        let shoppingModel = ShoppingViewModel(source: dataSource)
        _shopping = StateObject(wrappedValue: shoppingModel)
        _lists = StateObject(wrappedValue: ListsViewModel(source: dataSource))
        let weekModel = WeekViewModel(
            source: dataSource, now: now, clock: dataSource is DemoDataSource ? nil : { Date() }
        )
        // The demo (previews and UI tests) never sets real alarms and never talks to a watch.
        if !(dataSource is DemoDataSource) {
            let scheduler = SystemAlarmCenter.make().map { AlarmScheduler(center: $0) }
            weekModel.afterLoad = { [weak weekModel] calendars, memberId, date in
                if let scheduler {
                    await scheduler.sync(AlarmPlanner.planned(memberId: memberId, calendars: calendars, now: date))
                }
                let members = await weekModel?.accounts ?? []
                let shopping = try? await dataSource.loadShoppingList().items
                WatchSync.push(
                    calendars: calendars, members: members, now: date, shopping: shopping, using: WatchConnection.shared
                )
            }
            // What is bought or added changes the list on the watch.
            shoppingModel.afterChange = { [weak weekModel] in await weekModel?.load() }
        }
        // A task saved or deleted in the task list shows up in the week and sets its alarm right away.
        tasksModel.afterChange = { [weak weekModel] in await weekModel?.load() }
        // A tap on the watch finishes the task here; dictated text becomes a suggestion. The connection keeps every
        // command in the queue first; if it cannot be done now (not signed in, no network), it is tried again later.
        let badge = UNUserNotificationCenter.current()
        let inboxModel = InboxViewModel(source: dataSource, badge: badge)
        WatchConnection.shared.onCommand = { [weak tasksModel, weak shoppingModel] _ in
            let handler = WatchCommandHandler(tasks: tasksModel, inbox: inboxModel, shopping: shoppingModel)
            await WatchCommandQueue().drain { await handler.perform($0) }
        }
        _week = StateObject(wrappedValue: weekModel)
        _inbox = StateObject(wrappedValue: inboxModel)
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
        .task { await auth.start() }
        .onChange(of: auth.state) { _, _ in route = .start }
        // Once per sign-in (not once per screen): load the bell and ask for push.
        .task(id: auth.state) {
            guard auth.state == .signedIn else { return }
            await week.load()
            await inbox.load()
            let handler = WatchCommandHandler(tasks: tasks, inbox: inbox, shopping: shopping)
            await WatchCommandQueue().drain { await handler.perform($0) }
            await PushPermission.request()
            openSuggestionsIfRequested()
            openDayIfRequested()
            await AutoBackup.standard().runIfDue(source: dataSource)
            await digest.check()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active, auth.state == .signedIn else { return }
            // Coming back to the app: show what the family entered in the meantime.
            Task {
                // What the watch asked for while the app was closed is done first, so that the bell is up to date.
                let handler = WatchCommandHandler(tasks: tasks, inbox: inbox, shopping: shopping)
                await WatchCommandQueue().drain { await handler.perform($0) }
                await week.load()
                await tasks.load()
                await shopping.load()
                await inbox.load()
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
        .sheet(isPresented: $showAsk) {
            NavigationStack {
                PlaceholderView(title: "Frag die Familie", message: "Hier entsteht das Familiengedächtnis.")
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Fertig") { showAsk = false }
                        }
                    }
            }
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
                if route == .start { corner.padding(.horizontal, 20).padding(.top, 4) }
            }
        // The menu stays reachable from the start screen too (no tab is highlighted there).
        FloatingTabBar(selection: $route)
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
    }

    private var corner: some View {
        HStack(spacing: 10) {
            SearchButton { showAsk = true }
            bell
        }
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

    /// The bell, always visible at the top right. The way back to the start screen is the dandelion in the menu.
    private var topBar: some View {
        HStack {
            Spacer()
            corner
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
            StartView(model: week) { route = $0 }
        case .week:
            WeekView(model: week, openTask: openTask)
        case .tasks:
            TasksView(model: tasks)
        case .shopping:
            ShoppingView(model: shopping)
        case .lists:
            ListsView(model: lists)
        case .more:
            MoreView(source: dataSource, open: { route = $0 }, signOut: { Task { await auth.signOut() } })
        case .notifications:
            NotificationsView(source: dataSource, back: { route = .more })
        case .diagnosis:
            DiagnosisView(source: dataSource, lastSync: { week.lastLoadedAt }, back: { route = .more })
        }
    }
}
