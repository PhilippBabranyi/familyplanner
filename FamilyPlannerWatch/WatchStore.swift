import Foundation
import WatchConnectivity

/// Holds the last snapshot the phone sent. It is also saved, so the watch shows the list without the phone nearby.
final class WatchStore: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var snapshot: TodaySnapshot?

    private static let saveKey = "lastSnapshot"

    override init() {
        super.init()
        if let saved = UserDefaults.standard.data(forKey: Self.saveKey) {
            snapshot = try? JSONDecoder().decode(TodaySnapshot.self, from: saved)
        }
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Ticks a task off: the list changes at once and the phone is asked to save it. The request is queued by the
    /// system, so it also arrives when the phone is out of reach for a while.
    func complete(taskId: String) {
        guard let current = snapshot else { return }
        show(current.completing(taskId: taskId))
        guard WCSession.isSupported() else { return }
        WCSession.default.transferUserInfo(WatchCommand.completeTask(id: taskId).userInfo)
    }

    private func show(_ new: TodaySnapshot) {
        if let data = try? JSONEncoder().encode(new) { UserDefaults.standard.set(data, forKey: Self.saveKey) }
        DispatchQueue.main.async { self.snapshot = new }
    }

    private func take(_ context: [String: Any]) {
        guard let received = TodaySnapshot.decode(context: context) else { return }
        show(received)
    }

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        // The phone may have sent something while the watch app was not running.
        take(session.receivedApplicationContext)
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        take(applicationContext)
    }
}
