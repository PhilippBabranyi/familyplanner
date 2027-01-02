import Foundation
import WatchConnectivity
import WidgetKit

/// Holds the last snapshot the phone sent. It is also saved, so the watch shows the list without the phone nearby.
final class WatchStore: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var snapshot: TodaySnapshot?

    private static let saveKey = "lastSnapshot"

    override init() {
        super.init()
        if let saved = UserDefaults.standard.data(forKey: Self.saveKey) {
            let decoded = try? JSONDecoder().decode(TodaySnapshot.self, from: saved)
            snapshot = decoded
            applyLanguage(decoded)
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

    /// Takes an item off its list on the watch and asks the phone to tick it off there.
    func tick(listItemId: String) {
        guard let current = snapshot else { return }
        show(current.ticked(listItemId: listItemId))
        guard WCSession.isSupported() else { return }
        WCSession.default.transferUserInfo(WatchCommand.tickListItem(id: listItemId).userInfo)
    }

    /// Hands a dictated text to the phone, which lets the AI read it and shows the suggestion in the bell. The
    /// request is queued by the system like a tap on a task.
    func suggest(text: String) {
        guard WCSession.isSupported() else { return }
        WCSession.default.transferUserInfo(WatchCommand.suggestFromText(text).userInfo)
    }

    private func show(_ new: TodaySnapshot) {
        if let data = try? JSONEncoder().encode(new) {
            UserDefaults.standard.set(data, forKey: Self.saveKey)
            // The complication cannot ask the app: it reads this copy in the shared folder.
            SnapshotStore.shared.save(data)
            WidgetCenter.shared.reloadAllTimelines()
        }
        DispatchQueue.main.async {
            self.applyLanguage(new)
            self.snapshot = new
        }
    }

    /// The watch shows whatever language the phone sent with the snapshot, so app, widget and watch stay in step.
    private func applyLanguage(_ snapshot: TodaySnapshot?) {
        guard let raw = snapshot?.language, let language = AppLanguage(rawValue: raw) else { return }
        if LanguageManager.shared.language != language { LanguageManager.shared.language = language }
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
