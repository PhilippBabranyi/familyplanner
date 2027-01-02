import XCTest
@testable import FamilyPlanner

/// "In the U-Bahn without network I still see the last state, with a hint when it is from. Nothing is shown to the
/// next person after I sign out."
@MainActor
final class OfflineCacheTests: XCTestCase {
    private let tasksURL = URL(string: "https://example.supabase.co/rest/v1/tasks?select=*")!
    private var folder = URL(fileURLWithPath: "/tmp")
    private var session = URLSession.shared

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        OfflineFallbackProtocol.store = OfflineStore(directory: folder)
        session = OfflineFallbackProtocol.makeSession(databaseHost: "example.supabase.co")
        OfflineStatus.shared.markLive()
        OfflineFallbackProtocol.retryDelay = .milliseconds(5)
        OfflineStatus.shared.showDelay = .milliseconds(150)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        OfflineFallbackProtocol.databaseHost = nil
    }

    private func answer(_ body: String, status: Int = 200) -> OfflineFallbackProtocol.Transport {
        let url = tasksURL
        return { _ in
            let response = HTTPURLResponse(
                url: url, statusCode: status, httpVersion: nil, headerFields: ["Content-Type": "application/json"]
            )!
            return (Data(body.utf8), response)
        }
    }

    private func offline(_ code: URLError.Code = .notConnectedToInternet) -> OfflineFallbackProtocol.Transport {
        { _ in throw URLError(code) }
    }

    private func read(_ url: URL? = nil) async throws -> (String, Int) {
        let (data, response) = try await session.data(from: url ?? tasksURL)
        return (String(bytes: data, encoding: .utf8) ?? "", (response as? HTTPURLResponse)?.statusCode ?? 0)
    }

    func testWithNetworkTheFreshAnswerIsGivenAndNothingIsMarkedAsOld() async throws {
        OfflineFallbackProtocol.transport = answer("[1]")
        let (body, status) = try await read()
        XCTAssertEqual(body, "[1]")
        XCTAssertEqual(status, 200)
        XCTAssertNil(OfflineStatus.shared.staleSince)
    }

    func testWithoutNetworkTheLastGoodAnswerIsGivenAndMarkedAsOld() async throws {
        OfflineFallbackProtocol.transport = answer("[1]")
        _ = try await read()
        OfflineFallbackProtocol.transport = offline()
        let (body, status) = try await read()
        XCTAssertEqual(body, "[1]", "the kept answer")
        XCTAssertEqual(status, 200)
        XCTAssertNotNil(OfflineStatus.shared.staleSince, "the screen says that it shows an old state")
    }

    func testThePlaceWhereTheNetworkTimesOutCountsAsOfflineToo() async throws {
        OfflineFallbackProtocol.transport = answer("[1]")
        _ = try await read()
        OfflineFallbackProtocol.transport = offline(.timedOut)
        let (body, _) = try await read()
        XCTAssertEqual(body, "[1]")
    }

    func testWithoutNetworkAndWithoutAnythingKeptTheErrorStays() async throws {
        OfflineFallbackProtocol.transport = offline()
        do {
            _ = try await read()
            XCTFail("there is nothing to show")
        } catch let error as URLError {
            XCTAssertEqual(error.code, .notConnectedToInternet)
        }
        XCTAssertNil(OfflineStatus.shared.staleSince)
    }

    func testTheNewestGoodAnswerWinsAndComingBackOnlineClearsTheHint() async throws {
        OfflineFallbackProtocol.transport = answer("[1]")
        _ = try await read()
        OfflineFallbackProtocol.transport = answer("[1,2]")
        _ = try await read()
        OfflineFallbackProtocol.transport = offline()
        let (offlineBody, _) = try await read()
        XCTAssertEqual(offlineBody, "[1,2]")
        XCTAssertNotNil(OfflineStatus.shared.staleSince)
        OfflineFallbackProtocol.transport = answer("[3]")
        _ = try await read()
        XCTAssertNil(OfflineStatus.shared.staleSince, "online again")
    }

    // "I switch to another app and back: for a moment it says no network. It must not."
    func testAShortGapRightAfterComingBackDoesNotShowTheOldStateHint() async throws {
        OfflineFallbackProtocol.transport = answer("[1]")
        _ = try await read()
        let calls = CallCounter()
        let fresh = answer("[2]")
        OfflineFallbackProtocol.transport = { request in
            if calls.next() == 1 { throw URLError(.notConnectedToInternet) }
            return try await fresh(request)
        }
        let (body, _) = try await read()
        XCTAssertEqual(body, "[2]", "the second try brought the fresh answer")
        XCTAssertEqual(calls.count, 2)
        XCTAssertNil(OfflineStatus.shared.staleSince)
    }

    func testAChangeIsNeverTriedTwice() async throws {
        let calls = CallCounter()
        OfflineFallbackProtocol.transport = { _ in
            _ = calls.next()
            throw URLError(.notConnectedToInternet)
        }
        var request = URLRequest(url: tasksURL)
        request.httpMethod = "POST"
        request.httpBody = Data("{}".utf8)
        _ = try? await session.data(for: request)
        XCTAssertEqual(calls.count, 1)
    }

    func testTheHintAppearsOnlyAfterItHasLastedAMoment() async throws {
        OfflineFallbackProtocol.transport = answer("[1]")
        _ = try await read()
        OfflineFallbackProtocol.transport = offline()
        _ = try await read()
        XCTAssertNotNil(OfflineStatus.shared.staleSince)
        XCTAssertFalse(OfflineStatus.shared.isShown, "not yet")
        try await Task.sleep(for: .milliseconds(400))
        XCTAssertTrue(OfflineStatus.shared.isShown, "it lasted")
    }

    func testAHintThatIsGoneAgainBeforeItsTimeIsNeverShown() async throws {
        OfflineFallbackProtocol.transport = answer("[1]")
        _ = try await read()
        OfflineFallbackProtocol.transport = offline()
        _ = try await read()
        OfflineFallbackProtocol.transport = answer("[2]")
        _ = try await read()
        try await Task.sleep(for: .milliseconds(400))
        XCTAssertFalse(OfflineStatus.shared.isShown)
        XCTAssertNil(OfflineStatus.shared.staleSince)
    }

    func testAServerErrorIsNotCoveredUpWithOldData() async throws {
        OfflineFallbackProtocol.transport = answer("[1]")
        _ = try await read()
        OfflineFallbackProtocol.transport = answer("{\"message\":\"boom\"}", status: 500)
        let (body, status) = try await read()
        XCTAssertEqual(status, 500, "a real error of the server is shown as an error")
        XCTAssertTrue(body.contains("boom"))
    }

    func testAnErrorAnswerIsNeverKept() async throws {
        OfflineFallbackProtocol.transport = answer("{\"message\":\"no\"}", status: 401)
        _ = try await read()
        OfflineFallbackProtocol.transport = offline()
        do {
            _ = try await read()
            XCTFail("a refused read must not be kept")
        } catch {
            XCTAssertTrue(error is URLError)
        }
    }

    func testEveryAddressHasItsOwnKeptAnswer() async throws {
        let other = URL(string: "https://example.supabase.co/rest/v1/shopping_items?select=*")!
        OfflineFallbackProtocol.transport = answer("[\"tasks\"]")
        _ = try await read()
        OfflineFallbackProtocol.transport = answer("[\"shopping\"]")
        _ = try await read(other)
        OfflineFallbackProtocol.transport = offline()
        let (tasks, _) = try await read()
        let (shopping, _) = try await read(other)
        XCTAssertEqual(tasks, "[\"tasks\"]")
        XCTAssertEqual(shopping, "[\"shopping\"]")
    }

    func testOnlyTheDatabaseOfOurServerIsTouched() {
        func canInit(_ method: String, _ address: String) -> Bool {
            var request = URLRequest(url: URL(string: address)!)
            request.httpMethod = method
            return OfflineFallbackProtocol.canInit(with: request)
        }
        XCTAssertTrue(canInit("GET", "https://example.supabase.co/rest/v1/tasks"))
        XCTAssertFalse(canInit("GET", "https://example.supabase.co/auth/v1/user"), "the login is not kept")
        XCTAssertFalse(canInit("GET", "https://other.example.com/rest/v1/tasks"), "only our own server")
    }

    func testSigningOutForgetsEverythingThatWasKept() async throws {
        OfflineFallbackProtocol.transport = answer("[1]")
        _ = try await read()
        OfflineFallbackProtocol.store.clear()
        OfflineFallbackProtocol.transport = offline()
        do {
            _ = try await read()
            XCTFail("the next person must not see it")
        } catch {
            XCTAssertTrue(error is URLError)
        }
    }

    func testWhichErrorsMeanNoNetwork() {
        XCTAssertTrue(OfflineFallbackProtocol.isOfflineError(URLError(.notConnectedToInternet)))
        XCTAssertTrue(OfflineFallbackProtocol.isOfflineError(URLError(.networkConnectionLost)))
        let wrapped = NSError(
            domain: "Auth", code: 1, userInfo: [NSUnderlyingErrorKey: URLError(.timedOut)]
        )
        XCTAssertTrue(OfflineFallbackProtocol.isOfflineError(wrapped), "found below another error")
        XCTAssertFalse(OfflineFallbackProtocol.isOfflineError(URLError(.userAuthenticationRequired)))
        XCTAssertFalse(OfflineFallbackProtocol.isOfflineError(URLError(.cancelled)))
        XCTAssertFalse(OfflineFallbackProtocol.isOfflineError(NSError(domain: "x", code: 1)))
    }

    func testTheHintNamesTheTimeOrTheDay() {
        let calendar = WeekBuilder.calendar()
        let day = WeekBuilder.date(fromISO: "2026-12-18", calendar: calendar) ?? Date()
        let morning = calendar.date(bySettingHour: 8, minute: 5, second: 0, of: day) ?? day
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
        let sameDay = OfflineBanner.text(since: morning, now: noon, calendar: calendar)
        XCTAssertEqual(sameDay, "Kein Netz – Stand von 08:05 Uhr")
        let nextDay = calendar.date(byAdding: .day, value: 2, to: noon) ?? noon
        XCTAssertTrue(OfflineBanner.text(since: morning, now: nextDay, calendar: calendar).contains("Fr"))
    }
}

/// Counts the calls of a transport, from any thread.
private final class CallCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    var count: Int { lock.withLock { value } }
    func next() -> Int { lock.withLock { value += 1; return value } }
}
