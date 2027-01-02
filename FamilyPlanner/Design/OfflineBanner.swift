import SwiftUI

/// "Kein Netz – Stand von 18:42": shown while the screen is made of kept answers.
struct OfflineBanner: View {
    @ObservedObject private var status = OfflineStatus.shared

    var body: some View {
        if status.isShown, let since = status.staleSince {
            Text(OfflineBanner.text(since: since))
                .font(.app(.small, .semibold))
                .foregroundStyle(Theme.text)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Theme.butter, in: Capsule())
                .accessibilityIdentifier("offline-banner")
        }
    }

    static func text(since: Date, now: Date = Date(), calendar: Calendar = WeekBuilder.calendar()) -> String {
        let locale = LanguageManager.shared.language.locale
        let style = Date.FormatStyle(locale: locale).hour().minute()
        if calendar.isDate(since, inSameDayAs: now) {
            return tr("Kein Netz – Stand von \(since.formatted(style)) Uhr",
                      "No network – as of \(since.formatted(style))")
        }
        let day = Date.FormatStyle(locale: locale).weekday(.abbreviated).day().month(.abbreviated)
        return tr("Kein Netz – Stand von \(since.formatted(day)), \(since.formatted(style)) Uhr",
                  "No network – as of \(since.formatted(day)), \(since.formatted(style))")
    }
}
