import XCTest
@testable import FamilyPlanner

/// Records what the model asks for and answers with fixed weather.
private final class RecordingWeather: WeatherProviding, @unchecked Sendable {
    private let lock = NSLock()
    private var searches: [String] = []
    var asked: [String] { lock.withLock { searches } }
    var rainy: Set<String> = []

    func forecast(search: String, from first: String, to last: String) async -> [String: DayWeather] {
        lock.withLock { searches.append(search) }
        let wet = rainy.contains(search)
        let hours = (0..<24).map {
            WeatherHour(hour: $0, tempC: 5, rainMm: 0, rainChance: wet && $0 >= 14 ? 90 : 0)
        }
        return [first: DayWeather(minC: 3, maxC: 7, hours: hours)]
    }
}

private func source(places: [FamilyPlace]) async -> DemoDataSource {
    let source = DemoDataSource()
    await source.setPlaces(places)
    return source
}

@MainActor
final class WeatherModelTests: XCTestCase {
    private let today = WeekBuilder.calendar().date(from: DateComponents(year: 2026, month: 12, day: 24))!
    private let places = [
        FamilyPlace(name: "Zuhause", search: "Musterstadt"), FamilyPlace(name: "Schule", search: "Beispieldorf")
    ]

    func testWeatherAtHomeFromTheFamilyPlace() async {
        let provider = RecordingWeather()
        let model = WeatherModel(source: DemoDataSource(), provider: provider)
        await model.load(today: today)
        XCTAssertEqual(provider.asked, ["Musterstadt"])
        XCTAssertNotNil(model.weather(on: "2026-12-24"))
        XCTAssertNil(model.weather(on: "2026-12-25"), "no data for a day, no weather")
    }

    func testWithoutAHomePlaceThereIsNoWeather() async {
        let provider = RecordingWeather()
        let model = WeatherModel(source: await source(places: [places[1]]), provider: provider)
        await model.load(today: today)
        XCTAssertTrue(provider.asked.isEmpty, "nothing is asked without a place")
        XCTAssertNil(model.weather(on: "2026-12-24"))
    }

    func testPlaceOfAnAppointmentUsesItsOwnWeather() async {
        let provider = RecordingWeather()
        provider.rainy = ["Beispieldorf"]
        let model = WeatherModel(source: await source(places: places), provider: provider)
        await model.load(today: today)
        await model.prepare(place: "Schule", today: today)
        XCTAssertEqual(model.weather(forPlace: "Schule", on: "2026-12-24")?.kind, .rain)
        XCTAssertEqual(model.weather(on: "2026-12-24")?.kind, .dry, "at home it stays dry")
    }

    func testFreeTextPlaceIsLookedUpAsWritten() async {
        let provider = RecordingWeather()
        let model = WeatherModel(source: await source(places: places), provider: provider)
        await model.load(today: today)
        await model.prepare(place: "Schwimmbad Essen", today: today)
        XCTAssertTrue(provider.asked.contains("Schwimmbad Essen"))
        XCTAssertNotNil(model.weather(forPlace: "Schwimmbad Essen", on: "2026-12-24"))
    }

    func testAPlaceIsAskedForOnlyOnce() async {
        let provider = RecordingWeather()
        let model = WeatherModel(source: await source(places: places), provider: provider)
        await model.load(today: today)
        await model.prepare(place: "Schule", today: today)
        await model.prepare(place: " schule ", today: today)
        await model.prepare(place: "Schwimmbad Essen", today: today)
        await model.prepare(place: "Schwimmbad Essen", today: today)
        XCTAssertEqual(provider.asked.filter { $0 == "Beispieldorf" }.count, 1)
        XCTAssertEqual(provider.asked.filter { $0 == "Schwimmbad Essen" }.count, 1)
    }

    func testNoPlaceNoWeatherThere() async {
        let provider = RecordingWeather()
        let model = WeatherModel(source: await source(places: places), provider: provider)
        await model.load(today: today)
        await model.prepare(place: nil, today: today)
        await model.prepare(place: "   ", today: today)
        XCTAssertEqual(provider.asked, ["Musterstadt"])
        XCTAssertNil(model.weather(forPlace: nil, on: "2026-12-24"))
        XCTAssertNil(model.weather(forPlace: "", on: "2026-12-24"))
    }

    func testReloadingRefreshesTheOtherPlacesToo() async {
        let provider = RecordingWeather()
        let model = WeatherModel(source: await source(places: places), provider: provider)
        await model.load(today: today)
        await model.prepare(place: "Schule", today: today)
        await model.load(today: today)
        XCTAssertEqual(provider.asked.filter { $0 == "Beispieldorf" }.count, 2)
    }
}
