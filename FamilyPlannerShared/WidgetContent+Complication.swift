import Foundation

extension WidgetContent {
    /// The lines for the rectangular watch face complication: an open pickup first, then what is still ahead today.
    /// At most `limit` lines; an empty day says so in one line.
    func complicationLines(limit: Int) -> [String] {
        switch state {
        case .noData, .outdated:
            return [tr("App öffnen", "Open app")]
        case let .day(day):
            var lines: [String] = []
            if day.pickupOpen == true { lines.append(tr("🚗 Abholung offen", "🚗 Pickup open")) }
            lines += upcoming.map { "\($0.time ?? "•") \($0.title)" }
            if lines.isEmpty {
                return [day.holiday.map { tr("Ferien: \($0)", "Holiday: \($0)") }
                    ?? tr("Nichts mehr geplant", "Nothing left")]
            }
            return Array(lines.prefix(limit))
        }
    }

    /// The text around the corner complication: the same short line as the inline widget.
    var cornerLabel: String { inlineLine }
}
