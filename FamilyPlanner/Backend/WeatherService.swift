import Foundation

/// The forecast for a town over several days. Never throws: no data simply means no weather on the screen.
protocol WeatherProviding {
    /// The forecast of each day from `first` to `last` (`yyyy-MM-dd`), keyed by day. Days without data are missing.
    func forecast(search: String, from first: String, to last: String) async -> [String: DayWeather]
}

/// No weather (tests, previews): the screens simply show none.
struct NoWeather: WeatherProviding {
    func forecast(search: String, from first: String, to last: String) async -> [String: DayWeather] { [:] }
}

/// The free weather service Open-Meteo (no key). Any problem gives no data instead of an error.
struct OpenMeteoWeather: WeatherProviding {
    /// Asks for the data at an address; replaceable in tests.
    var fetch: (URL) async throws -> Data = { url in
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    func forecast(search: String, from first: String, to last: String) async -> [String: DayWeather] {
        guard let place = await locate(search), let url = Self.forecastURL(place, from: first, to: last),
              let data = try? await fetch(url) else { return [:] }
        return Self.days(in: data)
    }

    private struct Located: Decodable {
        var latitude: Double
        var longitude: Double
    }

    private func locate(_ search: String) async -> Located? {
        struct Answer: Decodable { var results: [Located]? }
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")
        components?.queryItems = [
            URLQueryItem(name: "name", value: search), URLQueryItem(name: "count", value: "1"),
            URLQueryItem(name: "language", value: "de"), URLQueryItem(name: "country", value: "DE")
        ]
        guard let url = components?.url, let data = try? await fetch(url) else { return nil }
        return (try? JSONDecoder().decode(Answer.self, from: data))?.results?.first
    }

    private static func forecastURL(_ place: Located, from first: String, to last: String) -> URL? {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: String(place.latitude)),
            URLQueryItem(name: "longitude", value: String(place.longitude)),
            URLQueryItem(name: "hourly", value: "temperature_2m,precipitation,precipitation_probability"),
            URLQueryItem(name: "timezone", value: "Europe/Berlin"),
            URLQueryItem(name: "start_date", value: first), URLQueryItem(name: "end_date", value: last)
        ]
        return components?.url
    }

    /// Cuts the hourly answer into days.
    static func days(in data: Data) -> [String: DayWeather] {
        struct Hourly: Decodable {
            var time: [String]
            var temperature2m: [Double?]
            var precipitation: [Double?]
            var precipitationProbability: [Int?]
            enum CodingKeys: String, CodingKey {
                case time, precipitation
                case temperature2m = "temperature_2m"
                case precipitationProbability = "precipitation_probability"
            }
        }
        struct Answer: Decodable { var hourly: Hourly? }
        guard let hourly = (try? JSONDecoder().decode(Answer.self, from: data))?.hourly else { return [:] }
        var byDay: [String: [WeatherHour]] = [:]
        for (index, time) in hourly.time.enumerated() where time.count >= 13 {
            guard index < hourly.temperature2m.count, let temp = hourly.temperature2m[index],
                  let hour = Int(time.dropFirst(11).prefix(2)) else { continue }
            let rain = index < hourly.precipitation.count ? hourly.precipitation[index] ?? 0 : 0
            let chance = index < hourly.precipitationProbability.count ? hourly.precipitationProbability[index] ?? 0 : 0
            byDay[String(time.prefix(10)), default: []].append(
                WeatherHour(hour: hour, tempC: temp, rainMm: rain, rainChance: chance)
            )
        }
        return byDay.mapValues { hours in
            let temps = hours.map(\.tempC)
            return DayWeather(minC: temps.min() ?? 0, maxC: temps.max() ?? 0, hours: hours)
        }
    }
}
