import Foundation
import WatchConnectivity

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
        using sender: WatchContextSending
    ) {
        let snapshot = TodaySnapshot.make(calendars: calendars, members: members, now: now)
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        sender.send(data)
    }
}

/// The real connection to a paired Apple Watch. Only the newest snapshot matters, so the "application context" is
/// used: the system keeps the last one and delivers it when the watch is reachable.
final class WatchConnection: NSObject, WatchContextSending, WCSessionDelegate {
    static let shared = WatchConnection()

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
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
}
