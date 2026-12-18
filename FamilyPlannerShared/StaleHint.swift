import Foundation

/// The line on the watch that says how old the shown state is, so nobody trusts Friday's state on Monday.
enum StaleHint {
    static func isNeeded(madeAt: Date, now: Date) -> Bool {
        now.timeIntervalSince(madeAt) > TodaySnapshot.staleAfter
    }

    static func text(madeAt: Date, now: Date, calendar: Calendar = .current) -> String {
        let locale = Locale(identifier: "de_DE")
        let time = madeAt.formatted(Date.FormatStyle(locale: locale).hour().minute())
        if calendar.isDate(madeAt, inSameDayAs: now) {
            return "Stand von \(time) Uhr. Öffne die App auf dem iPhone."
        }
        let day = madeAt.formatted(Date.FormatStyle(locale: locale).weekday(.abbreviated).day().month(.abbreviated))
        return "Stand von \(day), \(time) Uhr. Öffne die App auf dem iPhone."
    }
}
