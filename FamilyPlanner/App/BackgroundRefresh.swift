import Foundation
import WidgetKit

/// "The watch is up to date even when I have not opened the app": a push from the server wakes the phone, and
/// the phone loads the week and sends it to the watch.
@MainActor
enum BackgroundRefresh {
    /// Set by the app at start. Nil in UI tests and in previews: nothing is refreshed there.
    static var handler: (@MainActor () async -> Bool)?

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
