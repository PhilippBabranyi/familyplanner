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
    /// The chosen language (per device). Changing it rebuilds the signed-in UI so every text switches at once.
    @ObservedObject private var language = LanguageManager.shared
    @State private var navigation = AppNavigation()
    @State private var showSuggestions = false
    @State private var taskEditor: TaskEditorTarget?
    @State private var itemEditor: ItemEditorTarget?
    @State private var newTarget: NewTarget?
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
            content: { TaskFormSheet(model: tasks, target: $0, today: week.today) }
        )
        .sheet(item: $itemEditor) { ItemFormSheet(model: week, target: $0) }
        .task { await auth.start() }
        .onChange(of: auth.state) { _, _ in navigation = AppNavigation() }
        // Once per sign-in (not once per screen): load the bell and ask for push.
        .task(id: auth.state) {
            guard auth.state == .signedIn else { return }
            // First what the phone kept from last time, so that nothing jumps when the real answers arrive.
            await week.loadFromCache()
            await tasks.loadFromCache()
            await occasions.loadFromCache()
            await lists.loadNewsFromCache()
            await weather.loadFromCache(today: week.today)
            async let freshTasks: Void = tasks.load()
            await week.load()
            await freshTasks
            await occasions.load()
            await lists.loadNews()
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
                await lists.loadNews()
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
        // Switching the language forces a full rebuild, so every text switches at once. (Date and number
        // formatting stays on the device locale for now; following the app language comes in a later PR.)
        .id(language.language)
        // Outside of the id, so that it still sees the switch when the screen is rebuilt.
        .onChange(of: language.language) { _, chosen in
            // The pushes follow the language of the phone: tell the backend about the switch.
            guard auth.state == .signedIn, let token = PushState.lastToken else { return }
            Task { await inbox.registerDevice(token: token, language: chosen) }
        }
    }

    @ViewBuilder
    private var signedInContent: some View {
        MainPages(
            navigation: $navigation, tasks: tasks, lists: lists, week: week, weather: weather, occasions: occasions,
            digest: digest, source: dataSource, contacts: contacts, openTask: openTask,
            openAppointment: { itemEditor = ItemEditorTarget(item: $0, defaultDate: week.today) },
            signOut: { Task { await auth.signOut() } }
        )
        // Always at the top right, also while a page slides in.
        bell
            .padding(.trailing, BottomBar.margin)
            .padding(.top, PageFrame.bellTop(onSubpage: navigation.isOnSubpage))
            .animation(.default, value: navigation.isOnSubpage)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        UndoOverlay(
            week: week, tasks: tasks, lists: lists, occasions: occasions,
            isAboveField: navigation.tab == .lists && navigation.isOnSubpage
        )
        BottomControls(selection: navigation.tab, select: select) {
            // In the week a new appointment begins with the day that is looked at.
            let day = navigation.tab == .week ? week.shownDay : nil
            newTarget = NewTarget(date: day ?? week.today)
        }
        .modifier(NewFlow(
            target: $newTarget, inbox: inbox, tasks: tasks, week: week, occasions: occasions,
            nameNewList: {
                navigation.open(.lists)
                navigation.listPath = []
                lists.asksForNewList = true
            },
            openSuggestions: { showSuggestions = true }
        ))
    }

    private func select(_ route: Route) {
        let wasOpen = navigation.select(route)
        // "Woche" begins with today.
        if wasOpen, route == .week { week.goToToday() }
    }

    private var bell: some View {
        BellButton(count: inbox.count + week.openPickups().count) { showSuggestions = true }
    }

    /// A tap on a digest notification opens the week view on the day the message is about.
    private func openDayIfRequested() {
        guard let text = PushState.openDayRequested else { return }
        PushState.openDayRequested = nil
        guard let date = FormDates.date(fromISO: text) else { return }
        navigation.open(.week)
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
}
