import Foundation
import WatchConnectivity
import WidgetKit

/// Something that hands data to the watch (the real connection, or a fake in the tests).
protocol WatchContextSending {
    func send(_ data: Data)
}

enum WatchSync {
    /// Makes today's snapshot and sends it. Never fails loudly: the app works the same without a watch.
    static func push(
        calendars: [CalendarData],
        members: [Member],
        now: Date,
        lists: [TodaySnapshot.WatchList]? = nil,
        using sender: WatchContextSending,
        widgetStore: SnapshotStore = .shared,
        reloadWidgets: () -> Void = { WidgetCenter.shared.reloadAllTimelines() }
    ) {
        let snapshot = TodaySnapshot.makeWithWeek(calendars: calendars, members: members, now: now, lists: lists)
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        sender.send(data)
        // The Home Screen widget gets the same snapshot and is asked to show it.
        widgetStore.save(data)
        reloadWidgets()
    }
}

/// Taps from the watch that the phone could not save yet (no sign-in, no network). They are kept and tried again.
final class WatchCommandQueue {
    private static let key = "pendingWatchCommands"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var pending: [WatchCommand] {
        (defaults.array(forKey: Self.key) as? [[String: String]] ?? []).compactMap { WatchCommand(userInfo: $0) }
    }

    /// Reading and writing the list is one step at a time, so that two drains cannot overwrite each other.
    private static let listLock = NSLock()

    func add(_ command: WatchCommand) {
        Self.listLock.withLock {
            guard !pending.contains(command) else { return }
            save(pending + [command])
        }
    }

    private func remove(_ command: WatchCommand) {
        Self.listLock.withLock { save(pending.filter { $0 != command }) }
    }

    /// Commands that are being handled right now, by any drain in the app. Several places work off the queue (when a
    /// command arrives, when the app opens, after sign-in); a command that is still waiting for the AI is not yet
    /// removed, so without this a second drain would take it again and the suggestions would come twice.
    private static let inFlight = InFlight()

    private final class InFlight: @unchecked Sendable {
        private let lock = NSLock()
        private var commands: [WatchCommand] = []

        func claim(_ command: WatchCommand) -> Bool {
            lock.withLock {
                if commands.contains(command) { return false }
                commands.append(command)
                return true
            }
        }

        func release(_ command: WatchCommand) {
            lock.withLock { commands.removeAll { $0 == command } }
        }
    }

    /// Runs `handle` for each waiting command and keeps those for which it says false.
    /// A command that another drain is handling, or has just finished, is left alone.
    func drain(_ handle: (WatchCommand) async -> Bool) async {
        for command in pending {
            guard Self.inFlight.claim(command) else { continue }
            // The list that was read at the start may be old: another drain can have finished this one meanwhile.
            if pending.contains(command), await handle(command) {
                remove(command)
            }
            // Only after the result is known and the command is removed: a failed command is free to be tried again.
            Self.inFlight.release(command)
        }
    }

    private func save(_ commands: [WatchCommand]) {
        defaults.set(commands.compactMap { $0.userInfo as? [String: String] }, forKey: Self.key)
    }
}

/// The real connection to a paired Apple Watch. Only the newest snapshot matters, so the "application context" is
/// used: the system keeps the last one and delivers it when the watch is reachable.
final class WatchConnection: NSObject, WatchContextSending, WCSessionDelegate {
    static let shared = WatchConnection()

    /// Called on the main actor when the watch asks for something.
    var onCommand: (@MainActor (WatchCommand) async -> Void)?

    private override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func send(_ data: Data) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else { return }
        try? session.updateApplicationContext([TodaySnapshot.contextKey: data])
    }

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {}
    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        Task { @MainActor in await receive(userInfo) }
    }

    /// The command is written to the queue before anything else: when the phone starts the app in the background
    /// there is no screen yet and nobody to handle it, and it must not be lost. The queue is worked off as soon as
    /// the app is in front and signed in.
    @MainActor
    func receive(_ userInfo: [String: Any], queue: WatchCommandQueue = WatchCommandQueue()) async {
        guard let command = WatchCommand(userInfo: userInfo) else { return }
        queue.add(command)
        if let onCommand {
            await onCommand(command)
        } else {
            // No screen yet (the watch started the app in the background): work off the queue without one.
            await BackgroundRefresh.commandDrain?()
        }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
}
