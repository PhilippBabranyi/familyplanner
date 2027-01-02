import SwiftUI
import WidgetKit

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayEntry

    var body: some View {
        switch family {
        case .accessoryRectangular: lockScreen
        case .accessoryInline: Text(entry.content.inlineLine)
        case .accessoryCircular: circular
        default: homeScreen
        }
    }

    private var limit: Int {
        switch family {
        case .systemSmall: 3
        case .systemLarge: 8
        default: 4
        }
    }

    private var homeScreen: some View {
        VStack(alignment: .leading, spacing: 6) {
            switch entry.content.state {
            case .noData:
                message(tr("Öffne die App einmal, dann erscheint hier dein Tag.",
                           "Open the app once and your day shows up here."))
            case .outdated:
                message(tr("Stand zu alt – öffne die App zum Aktualisieren.",
                           "Too old — open the app to refresh."))
            case let .day(day):
                header(day)
                if let pickup = day.pickup { pickupLine(pickup, open: day.pickupOpen == true) }
                rows
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func header(_ day: TodaySnapshot) -> some View {
        Text(day.dayTitle)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(WidgetTheme.accent)
            .lineLimit(1)
    }

    private func pickupLine(_ text: String, open: Bool) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(open ? WidgetTheme.pickupOpen : WidgetTheme.text)
            .lineLimit(family == .systemSmall ? 2 : 1)
    }

    @ViewBuilder
    private var rows: some View {
        let shown = Array(entry.content.upcoming.prefix(limit))
        if shown.isEmpty, case let .day(day) = entry.content.state, day.pickup == nil {
            Text(day.holiday.map { tr("Ferien: \($0)", "Holiday: \($0)") } ?? tr("Nichts mehr geplant", "Nothing left"))
                .font(.system(size: 12))
                .foregroundStyle(WidgetTheme.muted)
        }
        ForEach(shown) { item in
            HStack(spacing: 6) {
                Text(item.time ?? "•")
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundStyle(WidgetTheme.muted)
                    .frame(width: 38, alignment: .leading)
                Text(item.title)
                    .font(.system(size: 12))
                    .foregroundStyle(WidgetTheme.text)
                    .lineLimit(1)
            }
        }
        let hidden = entry.content.remaining - shown.count
        if hidden > 0 {
            Text(tr("+ \(hidden) weitere", "+ \(hidden) more"))
                .font(.system(size: 11))
                .foregroundStyle(WidgetTheme.muted)
        }
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(WidgetTheme.muted)
    }

    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            if let count = entry.content.circularCount {
                VStack(spacing: 0) {
                    Text(entry.content.pickupIsOpen ? "🚗" : "\(count)").font(.title2.bold())
                    Text(entry.content.pickupIsOpen ? tr("offen", "open") : tr("heute", "today")).font(.system(size: 9))
                }
            } else {
                Image(systemName: "calendar")
            }
        }
    }

    private var lockScreen: some View {
        VStack(alignment: .leading, spacing: 2) {
            switch entry.content.state {
            case .noData, .outdated:
                Text(tr("App öffnen", "Open app")).font(.headline)
            case let .day(day):
                if let pickup = day.pickup { Text(pickup).font(.caption.bold()).lineLimit(2) }
                ForEach(entry.content.upcoming.prefix(day.pickup == nil ? 3 : 2)) { item in
                    Text("\(item.time ?? "•") \(item.title)").font(.caption).lineLimit(1)
                }
            }
        }
    }
}
