import Foundation

@MainActor
extension WeekViewModel {
    /// The ways to school or back that nobody has taken over, from today to the end of next week: "Mo 4.1.: Abholung
    /// Kim 15:20". What has to do with the past is not listed.
    func openWayLines(at now: Date) -> [String] {
        var lines: [String] = []
        for offset in [0, 7] {
            guard let start = calendar.date(byAdding: .day, value: offset, to: weekStart) else { continue }
            let week = entries(ofWeek: start, at: now)
            for day in Weekday.allCases {
                for entry in week[day] ?? [] where entry.isOpen {
                    guard case let .way(way) = entry.kind else { continue }
                    let time = entry.time.map { " \($0)" } ?? ""
                    lines.append("\(day.shortName) \(Self.shortDate(way.day)): \(way.title)\(time)")
                }
            }
        }
        return lines
    }

    /// "2026-01-04" as "4.1."
    static func shortDate(_ text: String) -> String {
        let parts = text.split(separator: "-")
        guard parts.count == 3, let month = Int(parts[1]), let day = Int(parts[2]) else { return text }
        return "\(day).\(month)."
    }
}
