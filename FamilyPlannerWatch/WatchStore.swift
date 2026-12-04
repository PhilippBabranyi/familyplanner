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

    private func take(_ context: [String: Any]) {
        guard let received = TodaySnapshot.decode(context: context),
              let data = context[TodaySnapshot.contextKey] as? Data else { return }
        UserDefaults.standard.set(data, forKey: Self.saveKey)
        DispatchQueue.main.async { self.snapshot = received }
    }

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        // The phone may have sent something while the watch app was not running.
        take(session.receivedApplicationContext)
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        take(applicationContext)
    }
}
