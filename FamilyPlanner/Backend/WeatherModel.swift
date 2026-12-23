import Foundation

/// Fixed weather for the demo (previews and UI tests): rain from 14 o'clock on every day, 4° to 8°.
struct DemoWeather: WeatherProviding {
    func forecast(search: String, from first: String, to last: String) async -> [String: DayWeather] {
        let calendar = WeekBuilder.calendar()
        guard let start = WeekBuilder.date(fromISO: first, calendar: calendar),
              let end = WeekBuilder.date(fromISO: last, calendar: calendar) else { return [:] }
        var result: [String: DayWeather] = [:]
        var day = start
        while day <= end {
            let hours = (0..<24).map {
                WeatherHour(hour: $0, tempC: 4 + Double($0 % 5), rainMm: 0, rainChance: (14...17).contains($0) ? 80 : 0)
            }
            result[WeekBuilder.isoString(day, calendar: calendar)] = DayWeather(minC: 4, maxC: 8, hours: hours)
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return result
    }
}

/// The weather shown in the app: at home for every day, and at the place of an appointment if it has one.
@MainActor
final class WeatherModel: ObservableObject {
    /// The name of the place that counts when an appointment has none.
    static let homeName = "Zuhause"
    /// The forecast covers this many days from today (the service knows about 16).
    static let daysAhead = 14

    @Published private(set) var homeDays: [String: DayWeather] = [:]
    /// Forecasts of other places, by lower-case search text.
    @Published private(set) var placeDays: [String: [String: DayWeather]] = [:]
    private(set) var places: [FamilyPlace] = []
    private let source: FamilyDataSource
    private let provider: WeatherProviding
    private let snapshot: WeatherSnapshotStore
    /// Places asked for so far (search text by lower-case key), to refresh them on every load.
    private var wantedPlaces: [String: String] = [:]

    init(source: FamilyDataSource, provider: WeatherProviding, snapshot: WeatherSnapshotStore = .standard) {
        self.source = source
        self.provider = provider
        self.snapshot = snapshot
    }

    /// Shows the last forecast kept on the phone at once, before the real one is asked for. Silent; it never
    /// replaces a forecast that has been loaded already.
    func loadFromCache(today: Date) async {
        guard homeDays.isEmpty else { return }
        let kept = await CacheFirst.run { await source.loadPlaces() }
        guard homeDays.isEmpty, let home = FamilyPlace.named(Self.homeName, in: kept),
              let days = snapshot.load(for: home.search) else { return }
        places = kept
        homeDays = days
    }

    /// Loads the places and the forecast at home. Problems only mean that no weather is shown.
    func load(today: Date) async {
        places = await source.loadPlaces()
        let calendar = WeekBuilder.calendar()
        guard let home = FamilyPlace.named(Self.homeName, in: places),
              let last = calendar.date(byAdding: .day, value: Self.daysAhead, to: today) else {
            homeDays = [:]
            return
        }
        let days = await provider.forecast(
            search: home.search,
            from: WeekBuilder.isoString(today, calendar: calendar),
            to: WeekBuilder.isoString(last, calendar: calendar)
        )
        // No answer (no network, service down) keeps the last forecast instead of wiping it.
        if !days.isEmpty {
            homeDays = days
            snapshot.save(days, for: home.search)
        }
        for search in wantedPlaces.values { await loadPlace(search, today: today) }
    }

    /// The search text for the place of an appointment: a family place by name ("Schule"), else the text itself.
    func search(forPlace place: String?) -> String? {
        let text = place?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !text.isEmpty else { return nil }
        return FamilyPlace.named(text, in: places)?.search ?? text
    }

    /// Makes sure the forecast for the place of an appointment is there. Does nothing without a place.
    func prepare(place: String?, today: Date) async {
        guard let search = search(forPlace: place) else { return }
        let key = search.lowercased()
        guard placeDays[key] == nil else { return }
        wantedPlaces[key] = search
        await loadPlace(search, today: today)
    }

    private func loadPlace(_ search: String, today: Date) async {
        let calendar = WeekBuilder.calendar()
        guard let last = calendar.date(byAdding: .day, value: Self.daysAhead, to: today) else { return }
        placeDays[search.lowercased()] = await provider.forecast(
            search: search,
            from: WeekBuilder.isoString(today, calendar: calendar),
            to: WeekBuilder.isoString(last, calendar: calendar)
        )
    }

    /// The weather at home on a day (`yyyy-MM-dd`).
    func weather(on day: String) -> DayWeather? { homeDays[day] }

    /// The weather for an appointment: at its place if it has one and the forecast is there, else nil.
    func weather(forPlace place: String?, on day: String) -> DayWeather? {
        guard let search = search(forPlace: place) else { return nil }
        return placeDays[search.lowercased()]?[day]
    }
}

/// The last forecast at home, kept on the phone, so that the weather is there when the app starts.
struct WeatherSnapshotStore {
    let directory: URL

    static var standard: WeatherSnapshotStore {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return WeatherSnapshotStore(directory: base.appendingPathComponent("weather", isDirectory: true))
    }

    private struct Kept: Codable {
        var search: String
        var days: [String: DayWeather]
    }

    private var file: URL { directory.appendingPathComponent("home.json") }

    func save(_ days: [String: DayWeather], for search: String) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(Kept(search: search, days: days)) else { return }
        try? data.write(to: file, options: .atomic)
    }

    /// Only for the same town: after the home place was changed an old forecast would be wrong.
    func load(for search: String) -> [String: DayWeather]? {
        guard let data = try? Data(contentsOf: file), let kept = try? JSONDecoder().decode(Kept.self, from: data),
              kept.search == search, !kept.days.isEmpty else { return nil }
        return kept.days
    }

    func clear() { try? FileManager.default.removeItem(at: directory) }
}
