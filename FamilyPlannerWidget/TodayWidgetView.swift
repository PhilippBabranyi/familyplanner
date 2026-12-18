import SwiftUI
import WidgetKit

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayEntry

    var body: some View {
        switch family {
        case .accessoryRectangular: lockScreen
        default: homeScreen
        }
    }

    private var limit: Int { family == .systemSmall ? 3 : 4 }

    private var homeScreen: some View {
        VStack(alignment: .leading, spacing: 6) {
            switch entry.content.state {
            case .noData:
                message("Öffne die App einmal, dann erscheint hier dein Tag.")
            case .outdated:
                message("Stand zu alt – öffne die App zum Aktualisieren.")
            case let .day(day, isToday):
                header(day, isToday: isToday)
                if let pickup = day.pickup { pickupLine(pickup, open: day.pickupOpen == true) }
                rows
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func header(_ day: TodaySnapshot, isToday: Bool) -> some View {
        Text(isToday ? day.dayTitle : "Morgen · \(day.dayTitle)")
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
        if shown.isEmpty, case let .day(day, _) = entry.content.state, day.pickup == nil {
            Text(day.holiday.map { "Ferien: \($0)" } ?? "Nichts mehr geplant")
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
        if entry.content.more > 0 {
            Text("+ \(entry.content.more) weitere")
                .font(.system(size: 11))
                .foregroundStyle(WidgetTheme.muted)
        }
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(WidgetTheme.muted)
    }

    private var lockScreen: some View {
        VStack(alignment: .leading, spacing: 2) {
            switch entry.content.state {
            case .noData, .outdated:
                Text("App öffnen").font(.headline)
            case let .day(day, _):
                if let pickup = day.pickup { Text(pickup).font(.caption.bold()).lineLimit(2) }
                ForEach(entry.content.upcoming.prefix(day.pickup == nil ? 3 : 2)) { item in
                    Text("\(item.time ?? "•") \(item.title)").font(.caption).lineLimit(1)
                }
            }
        }
    }
}
