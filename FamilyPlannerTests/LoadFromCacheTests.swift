import XCTest
@testable import FamilyPlanner

/// "When I start the app, the screens are filled at once with what the phone kept, and only changes jump in later."
@MainActor
final class LoadFromCacheTests: XCTestCase {
    private let url = URL(string: "https://example.supabase.co/rest/v1/tasks?select=*")!
    private var folder = URL(fileURLWithPath: "/tmp")
    private var session = URLSession.shared

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        OfflineFallbackProtocol.store = OfflineStore(directory: folder)
        session = OfflineFallbackProtocol.makeSession(databaseHost: "example.supabase.co")
        OfflineStatus.shared.markLive()
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        OfflineFallbackProtocol.databaseHost = nil
    }

    private func transport(_ body: String, counter: Counter) -> OfflineFallbackProtocol.Transport {
        let url = url
        return { _ in
            await counter.add()
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (Data(body.utf8), response)
        }
    }

    private func read() async throws -> String {
        let (data, _) = try await session.data(from: url)
        return String(bytes: data, encoding: .utf8) ?? ""
    }

    // MARK: The kept answers

    func testInsideCacheFirstTheKeptAnswerComesWithoutAskingTheServer() async throws {
        let counter = Counter()
        OfflineFallbackProtocol.transport = transport("[\"old\"]", counter: counter)
        _ = try await read()
        OfflineFallbackProtocol.transport = transport("[\"new\"]", counter: counter)
        let body = try await CacheFirst.run { try await read() }
        XCTAssertEqual(body, "[\"old\"]")
        let asked = await counter.value
        XCTAssertEqual(asked, 1, "only the first read asked the server")
        XCTAssertNil(OfflineStatus.shared.staleSince, "no 'old state' hint for the quick first picture")
    }

    func testInsideCacheFirstWithNothingKeptTheReadFails() async throws {
        let counter = Counter()
        OfflineFallbackProtocol.transport = transport("[\"new\"]", counter: counter)
        do {
            _ = try await CacheFirst.run { try await read() }
            XCTFail("nothing was kept, so nothing can come")
        } catch {}
        let asked = await counter.value
        XCTAssertEqual(asked, 0)
    }

    func testAfterCacheFirstTheServerIsAskedAgain() async throws {
        let counter = Counter()
        OfflineFallbackProtocol.transport = transport("[\"old\"]", counter: counter)
        _ = try await read()
        OfflineFallbackProtocol.transport = transport("[\"new\"]", counter: counter)
        _ = try await CacheFirst.run { try await read() }
        let body = try await read()
        XCTAssertEqual(body, "[\"new\"]")
        XCTAssertFalse(CacheFirst.isActive)
    }

    func testCacheFirstEndsEvenWhenItsWorkFails() async {
        struct Boom: Error {}
        _ = try? await CacheFirst.run { throw Boom() }
        XCTAssertFalse(CacheFirst.isActive)
    }

    // MARK: Week and tasks

    func testTheWeekIsFilledFromTheKeptAnswersWithoutAnErrorOrALoadedMark() async {
        let model = WeekViewModel(source: DemoDataSource())
        await model.loadFromCache()
        XCTAssertFalse(model.calendars.flatMap(\.items).isEmpty)
        XCTAssertNil(model.errorMessage)
        XCTAssertNil(model.lastLoadedAt, "the real load still has to come")
    }

    func testNothingKeptShowsNoErrorInTheWeek() async {
        let model = WeekViewModel(source: FailingSource())
        await model.loadFromCache()
        XCTAssertNil(model.errorMessage, "a missing picture of the past is no problem")
        XCTAssertTrue(model.calendars.flatMap(\.items).isEmpty)
    }

    func testTheKeptWeekNeverReplacesTheRealOne() async {
        let model = WeekViewModel(source: DemoDataSource())
        await model.load()
        let real = model.calendars.flatMap(\.items).map(\.id)
        await model.loadFromCache()
        XCTAssertEqual(model.calendars.flatMap(\.items).map(\.id), real)
        XCTAssertNotNil(model.lastLoadedAt)
    }

    func testTheTasksAreFilledFromTheKeptAnswers() async {
        let model = TasksViewModel(source: DemoDataSource())
        await model.loadFromCache()
        XCTAssertFalse(model.board.tasks.isEmpty)
        XCTAssertNil(model.errorMessage)
        XCTAssertNotNil(model.board.shownUntil, "the same limits as after a real load")
    }

    func testTheKeptTasksAlreadyKnowWhoIAmSoTheListsDoNotShuffleLater() async {
        let model = TasksViewModel(source: DemoDataSource())
        await model.loadFromCache()
        XCTAssertEqual(model.myName, "Alex")
        XCTAssertTrue(model.hasLoaded)
    }

    func testTheListsAppearTogetherWithMyName() async {
        let model = TasksViewModel(source: DemoDataSource())
        await model.load()
        XCTAssertEqual(model.myName, "Alex")
        XCTAssertTrue(model.hasLoaded)
    }

    func testEmptyTextsStayWhileReloadingOnceLoaded() async {
        let model = TasksViewModel(source: DemoDataSource())
        XCTAssertFalse(model.hasLoaded, "before anything is known, no 'nothing here' text")
        await model.load()
        XCTAssertTrue(model.hasLoaded)
        let reload = Task { await model.load() }
        XCTAssertTrue(model.hasLoaded, "a reload must not hide the texts again (they would pop back in and shift)")
        await reload.value
    }

    func testNothingKeptShowsNoErrorInTheTasks() async {
        let model = TasksViewModel(source: FailingSource())
        await model.loadFromCache()
        XCTAssertNil(model.errorMessage)
        XCTAssertTrue(model.board.tasks.isEmpty)
        XCTAssertFalse(model.hasLoaded)
    }

    func testTheKeptTasksNeverReplaceTheRealOnes() async {
        let model = TasksViewModel(source: DemoDataSource())
        await model.load()
        let real = model.board.tasks.map(\.id)
        await model.loadFromCache()
        XCTAssertEqual(model.board.tasks.map(\.id), real)
    }

    // MARK: Weather

    private func weatherFolder() -> WeatherSnapshotStore {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        return WeatherSnapshotStore(directory: folder)
    }

    private let today = WeekBuilder.calendar().date(from: DateComponents(year: 2026, month: 12, day: 24))!

    func testTheWeatherComesBackAfterARestartBeforeTheServiceAnswers() async {
        let store = weatherFolder()
        let first = WeatherModel(source: DemoDataSource(), provider: DemoWeather(), snapshot: store)
        await first.load(today: today)
        XCTAssertNotNil(first.weather(on: "2026-12-24"))

        let restarted = WeatherModel(source: DemoDataSource(), provider: NoWeather(), snapshot: store)
        await restarted.loadFromCache(today: today)
        XCTAssertEqual(restarted.weather(on: "2026-12-24"), first.weather(on: "2026-12-24"))
    }

    func testAnOldForecastOfAnotherTownIsNotShown() async {
        let store = weatherFolder()
        store.save(DayWeatherSample.days, for: "Anderestadt")
        let model = WeatherModel(source: DemoDataSource(), provider: NoWeather(), snapshot: store)
        await model.loadFromCache(today: today)
        XCTAssertNil(model.weather(on: "2026-12-24"))
    }

    func testNothingKeptMeansNoWeatherAndNoError() async {
        let model = WeatherModel(source: DemoDataSource(), provider: NoWeather(), snapshot: weatherFolder())
        await model.loadFromCache(today: today)
        XCTAssertNil(model.weather(on: "2026-12-24"))
    }

    func testAnEmptyAnswerDoesNotOverwriteTheKeptForecast() async {
        let store = weatherFolder()
        let first = WeatherModel(source: DemoDataSource(), provider: DemoWeather(), snapshot: store)
        await first.load(today: today)
        let offline = WeatherModel(source: DemoDataSource(), provider: NoWeather(), snapshot: store)
        await offline.load(today: today)
        let again = WeatherModel(source: DemoDataSource(), provider: NoWeather(), snapshot: store)
        await again.loadFromCache(today: today)
        XCTAssertNotNil(again.weather(on: "2026-12-24"), "no network once must not erase the last good forecast")
    }

    func testNoAnswerFromTheServiceKeepsTheForecastOnTheScreen() async {
        let store = weatherFolder()
        let model = WeatherModel(source: DemoDataSource(), provider: DemoWeather(), snapshot: store)
        await model.load(today: today)
        let before = model.weather(on: "2026-12-24")
        XCTAssertNotNil(before)
        let offline = WeatherModel(source: DemoDataSource(), provider: NoWeather(), snapshot: store)
        await offline.loadFromCache(today: today)
        await offline.load(today: today)
        XCTAssertEqual(offline.weather(on: "2026-12-24"), before, "no answer must not wipe the shown forecast")
    }

    func testSigningOutForgetsTheKeptForecast() {
        let store = weatherFolder()
        store.save(DayWeatherSample.days, for: "Musterstadt")
        store.clear()
        XCTAssertNil(store.load(for: "Musterstadt"))
    }

    // MARK: Start page

    func testTheStartPageDateHasTheYear() {
        let date = WeekBuilder.calendar().date(from: DateComponents(year: 2026, month: 12, day: 23))!
        XCTAssertEqual(StartView.dateTitle(for: date), "MITTWOCH · 23. DEZEMBER 2026")
    }
}

private enum DayWeatherSample {
    static let days = ["2026-12-24": DayWeather(minC: 1, maxC: 5, hours: [])]
}

private actor Counter {
    private(set) var value = 0
    func add() { value += 1 }
}
