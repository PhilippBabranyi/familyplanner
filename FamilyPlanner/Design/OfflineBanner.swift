import SwiftUI

/// "Kein Netz – Stand von 18:42": shown while the screen is made of kept answers.
struct OfflineBanner: View {
    @ObservedObject private var status = OfflineStatus.shared

    var body: some View {
        if let since = status.staleSince {
            Text(OfflineBanner.text(since: since))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.text)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Theme.butter, in: Capsule())
                .accessibilityIdentifier("offline-banner")
        }
    }

    static func text(since: Date, now: Date = Date(), calendar: Calendar = WeekBuilder.calendar()) -> String {
        let style = Date.FormatStyle(locale: Locale(identifier: "de_DE")).hour().minute()
        if calendar.isDate(since, inSameDayAs: now) { return "Kein Netz – Stand von \(since.formatted(style)) Uhr" }
        let day = Date.FormatStyle(locale: Locale(identifier: "de_DE")).weekday(.abbreviated).day().month(.abbreviated)
        return "Kein Netz – Stand von \(since.formatted(day)), \(since.formatted(style)) Uhr"
    }
}
