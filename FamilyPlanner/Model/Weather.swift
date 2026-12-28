import Foundation

/// One hour of the forecast.
struct WeatherHour: Equatable, Codable {
    /// 0 to 23
    var hour: Int
    var tempC: Double
    var rainMm: Double
    /// Chance of rain in percent.
    var rainChance: Int

    var isRainy: Bool { rainChance >= 50 || rainMm >= 0.3 }
}

/// How a day counts: rain wins over frost, frost over heat.
enum WeatherKind: Equatable {
    case rain, frost, heat, dry
}

/// The forecast of one day at one place. The wording is the same as in the pushes (see `weather.ts` of the server).
struct DayWeather: Equatable, Codable {
    var minC: Double
    var maxC: Double
    var hours: [WeatherHour]

    /// Rain only counts while people are up: from 6 to 21 o'clock.
    private static let dayHours = 6...21
    /// From this many rainy hours in the daytime it rains "the whole day".
    private static let wholeDayHours = 8
    private static let heatFromC = 28

    private var rainyDayHours: [WeatherHour] {
        hours.filter { Self.dayHours.contains($0.hour) && $0.isRainy }
    }

    private static func degrees(_ value: Double) -> Int {
        let rounded = Int(value.rounded())
        return rounded == 0 ? 0 : rounded
    }

    var kind: WeatherKind {
        if !rainyDayHours.isEmpty { return .rain }
        if Self.degrees(minC) <= 0 { return .frost }
        if Self.degrees(maxC) >= Self.heatFromC { return .heat }
        return .dry
    }

    /// "4° bis 8°", or "6°" when both are the same.
    var range: String {
        let low = Self.degrees(minC)
        let high = Self.degrees(maxC)
        return low == high ? "\(low)°" : "\(low)° bis \(high)°"
    }

    var symbol: String {
        switch kind {
        case .rain: "☔"
        case .frost: "🥶"
        case .heat: "🥵"
        case .dry: "🌤️"
        }
    }

    /// The hint of the day: "☔ 4° bis 8°, Regen ab 14 Uhr – Regenjacke mitgeben".
    var line: String {
        let rainy = rainyDayHours
        if rainy.count >= Self.wholeDayHours { return "☔ \(range), den ganzen Tag Regen – Regenjacke mitgeben" }
        if let first = rainy.first { return "☔ \(range), Regen ab \(first.hour) Uhr – Regenjacke mitgeben" }
        switch kind {
        case .frost: return "🥶 \(range), Frost – warm anziehen"
        case .heat: return "🥵 \(range), heiß – Sonnencreme und Wasser mitgeben"
        default: return "🌤️ \(range), trocken"
        }
    }

    /// The same hint for the app, without the advice for the pickups: "☔ 4° bis 8°, Regen ab 14 Uhr".
    var appLine: String {
        let rainy = rainyDayHours
        if rainy.count >= Self.wholeDayHours { return "☔ \(range), den ganzen Tag Regen" }
        if let first = rainy.first { return "☔ \(range), Regen ab \(first.hour) Uhr" }
        switch kind {
        case .frost: return "🥶 \(range), Frost"
        case .heat: return "🥵 \(range), heiß"
        default: return "🌤️ \(range), trocken"
        }
    }

    /// What the weather at the place of an appointment means for it.
    func hint(at time: TimeOfDay) -> String {
        rains(around: time) ? "☔ Regen zur Terminzeit" : "\(range), kein Regen"
    }

    /// True if it rains in the hour of `time` or the hour after it.
    func rains(around time: TimeOfDay) -> Bool {
        hours.contains { ($0.hour == time.hour || $0.hour == time.hour + 1) && $0.isRainy }
    }
}

/// A named place of the family ("Zuhause", "Schule") and the town the weather service looks up for it.
struct FamilyPlace: Equatable, Codable {
    var name: String
    var search: String

    static func named(_ name: String, in places: [FamilyPlace]) -> FamilyPlace? {
        let wanted = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return places.first { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == wanted }
    }
}
