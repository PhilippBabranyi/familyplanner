import SwiftUI

/// The weather hint of a day, e.g. "☔ 4° bis 8°, Regen ab 14 Uhr". Used on the start page and
/// in the week, so that both say the same.
struct WeatherLine: View {
    let weather: DayWeather

    var body: some View {
        Text(weather.appLine)
            .font(.system(size: 15))
            .foregroundStyle(Theme.text)
            .accessibilityIdentifier("weather-line")
    }
}

/// The weather of one day as a card in the week.
struct WeatherCard: View {
    let weather: DayWeather

    var body: some View {
        WeatherLine(weather: weather)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(Theme.surface, in: Capsule())
            .accessibilityIdentifier("weather-card")
    }
}
