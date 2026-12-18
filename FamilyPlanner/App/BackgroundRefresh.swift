import Foundation
import UserNotifications
import WidgetKit

/// "The watch is up to date even when I have not opened the app": a push from the server wakes the phone, and
/// the phone loads the week and sends it to the watch.
@MainActor
enum BackgroundRefresh {
    /// Set by the app at start. Nil in UI tests and in previews: nothing is refreshed there.
    static var handler: (@MainActor () async -> Bool)?

    /// Set by the app at start: works off what the watch asked for when the app runs without a screen.
    private static var draining = false
    static var commandDrain: (@MainActor () async -> Void)?

    /// Works off the waiting requests of the watch without a screen. A dictated text is read by the AI and lands in
    /// the bell. Requests that need the screen's models (ticking a task, the shopping list) stay in the queue until
    /// the app is opened. Nothing is done if nobody is signed in.
    static func drainCommands(
        auth: AuthModel,
        source: FamilyDataSource,
        queue: WatchCommandQueue = WatchCommandQueue(),
        badge: BadgeSetting? = UNUserNotificationCenter.current()
    ) async {
        // Several requests arrive one after the other: a second run must not send the same text again.
        guard !draining else { return }
        draining = true
        defer { draining = false }
        if auth.state != .signedIn { await auth.start() }
        guard auth.state == .signedIn else { return }
        let inbox = InboxViewModel(source: source, badge: badge)
        let handler = WatchCommandHandler(tasks: nil, inbox: inbox, shopping: nil)
        await queue.drain { await handler.perform($0) }
    }

    /// Brings the alarms, the watch and the widget up to date after every load of the week.
    static func attachSync(
        to weekModel: WeekViewModel,
        source: FamilyDataSource,
        scheduler: AlarmScheduler? = SystemAlarmCenter.make().map { AlarmScheduler(center: $0) },
        sender: WatchContextSending = WatchConnection.shared,
        widgetStore: SnapshotStore = .shared,
        reloadWidgets: @escaping () -> Void = { WidgetCenter.shared.reloadAllTimelines() }
    ) {
        weekModel.afterLoad = { [weak weekModel] calendars, memberId, date in
            if let scheduler {
                await scheduler.sync(AlarmPlanner.planned(memberId: memberId, calendars: calendars, now: date))
            }
            let members = await weekModel?.accounts ?? []
            let shopping = try? await source.loadShoppingList().items
            WatchSync.push(
                calendars: calendars, members: members, now: date, shopping: shopping, using: sender,
                widgetStore: widgetStore, reloadWidgets: reloadWidgets
            )
        }
    }

    /// Loads the week and sends it on. False if nobody is signed in (then there is nothing to send).
    static func refresh(
        auth: AuthModel,
        source: FamilyDataSource,
        scheduler: AlarmScheduler? = SystemAlarmCenter.make().map { AlarmScheduler(center: $0) },
        sender: WatchContextSending = WatchConnection.shared,
        widgetStore: SnapshotStore = .shared,
        reloadWidgets: @escaping () -> Void = { WidgetCenter.shared.reloadAllTimelines() }
    ) async -> Bool {
        if auth.state != .signedIn { await auth.start() }
        guard auth.state == .signedIn else { return false }
        let model = WeekViewModel(source: source, now: Date(), clock: { Date() })
        attachSync(
            to: model, source: source, scheduler: scheduler, sender: sender,
            widgetStore: widgetStore, reloadWidgets: reloadWidgets
        )
        await model.load()
        return true
    }
}
