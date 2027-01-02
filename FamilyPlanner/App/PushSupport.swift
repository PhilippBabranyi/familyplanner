import UIKit
import UserNotifications

extension Notification.Name {
    /// Posted with the push address of this phone as a hex string.
    static let pushTokenReceived = Notification.Name("de.babranyi.familyplanner.pushTokenReceived")
    /// Posted when the person taps a push notification: the bell should open.
    static let openSuggestions = Notification.Name("de.babranyi.familyplanner.openSuggestions")
    /// Posted when the person taps a push notification about a day: the week view opens on that day.
    static let openDay = Notification.Name("de.babranyi.familyplanner.openDay")
}

/// Remembers a tap on a notification that arrived before the screen was ready (cold start).
enum PushState {
    static var openSuggestionsRequested = false
    /// `yyyy-MM-dd` of a day to open, from a tap on a digest notification.
    static var openDayRequested: String?
    /// When this phone last handed its push address to the backend successfully.
    static var registeredAt: Date?
    /// The push address of this phone from the last start, to register it again when the language changes.
    static var lastToken: String?
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        let token = deviceToken.map { String(format: "%02x", $0) }.joined()
        NotificationCenter.default.post(name: .pushTokenReceived, object: token)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        // Push is optional: the app works without it, so there is nothing to show.
    }

    /// A push wakes the app in the background: it loads the week and sends it to the watch.
    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        Task { @MainActor in
            let refreshed = await BackgroundRefresh.handler?() ?? false
            completionHandler(refreshed ? .newData : .noData)
        }
    }

    /// Show the banner even while the app is open.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if let day = response.notification.request.content.userInfo["day"] as? String {
            PushState.openDayRequested = day
            NotificationCenter.default.post(name: .openDay, object: nil)
        } else {
            PushState.openSuggestionsRequested = true
            NotificationCenter.default.post(name: .openSuggestions, object: nil)
        }
        completionHandler()
    }
}

@MainActor
enum PushPermission {
    /// Asks for permission (only the first time) and registers for push. Does nothing in UI tests.
    static func request() async {
        guard !ProcessInfo.processInfo.arguments.contains("-uitesting") else { return }
        let granted = (try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        if granted { UIApplication.shared.registerForRemoteNotifications() }
    }
}

/// Something that can show a number on the app icon: the system's notification center (tests use a fake).
protocol BadgeSetting {
    func setBadgeCount(_ count: Int) async throws
}

extension UNUserNotificationCenter: BadgeSetting {}

enum PushBadge {
    /// Puts the number of open suggestions on the app icon (0 takes it off). Without permission for numbers
    /// this does nothing.
    static func show(_ count: Int, using center: BadgeSetting = UNUserNotificationCenter.current()) async {
        try? await center.setBadgeCount(count)
    }
}

/// A push address and the language the phone wants its pushes in.
struct RegisteredDevice: Equatable {
    let token: String
    let language: String
}
