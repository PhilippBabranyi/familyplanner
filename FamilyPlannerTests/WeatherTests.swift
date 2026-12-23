import XCTest
@testable import FamilyPlanner

/// "If it rains, I want to see it at once: at home, and at the place of the appointment."
final class WeatherTests: XCTestCase {
    private func day(min: Double = 4, max: Double = 8, rainyFrom: Int? = nil, rainyTo: Int = 23) -> DayWeather {
        let hours = (0..<24).map { hour -> WeatherHour in
            let wet = rainyFrom.map { hour >= $0 && hour <= rainyTo } ?? false
            return WeatherHour(hour: hour, tempC: 5, rainMm: wet ? 1 : 0, rainChance: wet ? 80 : 0)
        }
        return DayWeather(minC: min, maxC: max, hours: hours)
    }

    // MARK: Wording (the same as the pushes)

    func testDryDay() {
        XCTAssertEqual(day().line, "🌤️ 4° bis 8°, trocken")
        XCTAssertEqual(day().kind, .dry)
    }

    func testRainFromAnHourOn() {
        let rainy = day(rainyFrom: 14, rainyTo: 17)
        XCTAssertEqual(rainy.line, "☔ 4° bis 8°, Regen ab 14 Uhr – Regenjacke mitgeben")
        XCTAssertEqual(day(rainyFrom: 14, rainyTo: 17).kind, .rain)
    }

    func testTheAppSaysTheSameWithoutTheAdvice() {
        XCTAssertEqual(day().appLine, "🌤️ 4° bis 8°, trocken")
        XCTAssertEqual(day(rainyFrom: 14, rainyTo: 17).appLine, "☔ 4° bis 8°, Regen ab 14 Uhr")
        XCTAssertEqual(day(rainyFrom: 6).appLine, "☔ 4° bis 8°, den ganzen Tag Regen")
        XCTAssertEqual(day(min: -3, max: 2).appLine, "🥶 -3° bis 2°, Frost")
        XCTAssertEqual(day(min: 18, max: 31).appLine, "🥵 18° bis 31°, heiß")
    }

    func testRainTheWholeDay() {
        XCTAssertEqual(day(rainyFrom: 6).line, "☔ 4° bis 8°, den ganzen Tag Regen – Regenjacke mitgeben")
    }

    func testRainAtNightDoesNotCount() {
        XCTAssertEqual(day(rainyFrom: 22).kind, .dry, "nobody is out at 22 o'clock")
        XCTAssertEqual(day(rainyFrom: 0, rainyTo: 4).line, "🌤️ 4° bis 8°, trocken")
    }

    func testFrostAndHeat() {
        XCTAssertEqual(day(min: -3, max: 2).line, "🥶 -3° bis 2°, Frost – warm anziehen")
        XCTAssertEqual(day(min: 18, max: 31).line, "🥵 18° bis 31°, heiß – Sonnencreme und Wasser mitgeben")
    }

    func testRainWinsOverFrost() {
        XCTAssertEqual(day(min: -2, max: 1, rainyFrom: 8).kind, .rain)
    }

    func testSameTemperatureAndNoMinusZero() {
        XCTAssertEqual(day(min: 6, max: 6).range, "6°")
        XCTAssertEqual(day(min: -0.2, max: 3).range, "0° bis 3°")
    }

    func testRainChanceAloneCounts() {
        var weather = day()
        weather.hours[10] = WeatherHour(hour: 10, tempC: 5, rainMm: 0, rainChance: 50)
        XCTAssertEqual(weather.line, "☔ 4° bis 8°, Regen ab 10 Uhr – Regenjacke mitgeben")
        weather.hours[10] = WeatherHour(hour: 10, tempC: 5, rainMm: 0, rainChance: 49)
        XCTAssertEqual(weather.kind, .dry)
    }

    // MARK: Time of an appointment

    func testRainAroundTheTimeOfAnAppointment() {
        let weather = day(rainyFrom: 15, rainyTo: 16)
        XCTAssertTrue(weather.rains(around: .at(15, 30)))
        XCTAssertTrue(weather.rains(around: .at(14, 45)), "the next hour counts too")
        XCTAssertTrue(weather.rains(around: .at(16, 0)))
        XCTAssertFalse(weather.rains(around: .at(13, 0)))
        XCTAssertFalse(weather.rains(around: .at(17, 0)))
    }

    func testHintAtThePlace() {
        let wet = day(rainyFrom: 15, rainyTo: 16)
        XCTAssertEqual(WeekItemRow.placeHint(wet, at: .at(15, 30)), "☔ Regen zur Terminzeit")
        XCTAssertEqual(WeekItemRow.placeHint(wet, at: .at(9, 0)), "4° bis 8°, kein Regen")
    }

    // MARK: Places

    func testAFamilyPlaceIsFoundByName() {
        let places = [
            FamilyPlace(name: "Zuhause", search: "Musterstadt"), FamilyPlace(name: "Schule", search: "Beispieldorf")
        ]
        XCTAssertEqual(FamilyPlace.named("schule", in: places)?.search, "Beispieldorf")
        XCTAssertEqual(FamilyPlace.named("  Schule ", in: places)?.search, "Beispieldorf")
        XCTAssertNil(FamilyPlace.named("Schwimmbad", in: places))
    }

    // MARK: Service answer

    func testOpenMeteoAnswerIsCutIntoDays() throws {
        let json = """
        {"hourly":{"time":["2026-12-24T00:00","2026-12-24T01:00","2026-12-25T00:00"],
        "temperature_2m":[1.5,-1.0,7.0],"precipitation":[0,0.4,null],"precipitation_probability":[0,10,null]}}
        """
        let days = OpenMeteoWeather.days(in: Data(json.utf8))
        XCTAssertEqual(Set(days.keys), ["2026-12-24", "2026-12-25"])
        XCTAssertEqual(days["2026-12-24"]?.minC, -1.0)
        XCTAssertEqual(days["2026-12-24"]?.maxC, 1.5)
        XCTAssertEqual(days["2026-12-24"]?.hours.count, 2)
        XCTAssertEqual(days["2026-12-25"]?.hours.first?.rainMm, 0, "a missing value counts as no rain")
    }

    func testGarbageGivesNoWeather() {
        XCTAssertTrue(OpenMeteoWeather.days(in: Data("nonsense".utf8)).isEmpty)
        XCTAssertTrue(OpenMeteoWeather.days(in: Data("{}".utf8)).isEmpty)
    }

    func testFailingServiceGivesNoWeatherInsteadOfAnError() async {
        var service = OpenMeteoWeather()
        service.fetch = { _ in throw URLError(.notConnectedToInternet) }
        let days = await service.forecast(search: "Musterstadt", from: "2026-12-24", to: "2026-12-30")
        XCTAssertTrue(days.isEmpty)
    }

    func testServiceAsksForTheTownThenForTheForecast() async {
        var service = OpenMeteoWeather()
        let asked = AskedAddresses()
        service.fetch = { url in
            await asked.add(url.absoluteString)
            if url.host == "geocoding-api.open-meteo.com" {
                return Data(#"{"results":[{"latitude":51.5,"longitude":6.8}]}"#.utf8)
            }
            let hourly = #"{"time":["2026-12-24T10:00"],"temperature_2m":[3],"#
                + #""precipitation":[0],"precipitation_probability":[0]}"#
            return Data(#"{"hourly":\#(hourly)}"#.utf8)
        }
        let days = await service.forecast(search: "Musterstadt", from: "2026-12-24", to: "2026-12-24")
        XCTAssertEqual(days["2026-12-24"]?.minC, 3)
        let all = await asked.all
        XCTAssertEqual(all.count, 2)
        XCTAssertTrue(all[0].contains("name=Musterstadt"))
        XCTAssertTrue(all[1].contains("latitude=51.5") && all[1].contains("start_date=2026-12-24"))
    }
}

private actor AskedAddresses {
    private(set) var all: [String] = []
    func add(_ address: String) { all.append(address) }
}
