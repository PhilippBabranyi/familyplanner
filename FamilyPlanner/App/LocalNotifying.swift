import UserNotifications

/// A short message on the phone from the app itself (not from the server).
protocol LocalNotifying {
    func notify(title: String, body: String) async
}

struct SystemNotifier: LocalNotifying {
    func notify(title: String, body: String) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(request)
    }
}
