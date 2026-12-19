import XCTest
@testable import FamilyPlanner

private final class Server: @unchecked Sendable {
    private let lock = NSLock()
    private var reads: [String: Int] = [:]
    private var lists: [String: String]
    private(set) var writeBodies: [Data] = []
    var writeStatus = 204

    init(_ lists: [String: String]) { self.lists = lists }

    func readCount(_ path: String) -> Int { lock.withLock { reads[path] ?? 0 } }
    func set(_ path: String, _ body: String) { lock.withLock { lists[path] = body } }

    func handle(_ request: URLRequest) -> (Data, HTTPURLResponse) {
        let url = request.url!
        return lock.withLock {
            if request.httpMethod == "GET" {
                reads[url.path, default: 0] += 1
                let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
                return (Data((lists[url.path] ?? "[]").utf8), response)
            }
            var body = Data()
            if let stream = request.httpBodyStream {
                stream.open()
                var buffer = [UInt8](repeating: 0, count: 1024)
                while stream.hasBytesAvailable {
                    let count = stream.read(&buffer, maxLength: buffer.count)
                    if count <= 0 { break }
                    body.append(buffer, count: count)
                }
                stream.close()
            } else if let data = request.httpBody {
                body = data
            }
            writeBodies.append(body)
            return (Data(), HTTPURLResponse(url: url, statusCode: writeStatus, httpVersion: nil, headerFields: nil)!)
        }
    }
}

/// "I dismissed the suggestion, went offline, and it was back." After every change that worked, the kept answers
/// must be brought up to date, so the offline view shows what the server shows.
@MainActor
final class OfflineCacheAfterChangeTests: XCTestCase {
    private let base = "https://example.supabase.co/rest/v1/"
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

    private func get(_ path: String) async throws -> String {
        let (data, _) = try await session.data(from: URL(string: base + path)!)
        return String(bytes: data, encoding: .utf8) ?? ""
    }

    @discardableResult
    private func write(_ method: String, _ path: String, body: String = "{}") async throws -> Int {
        var request = URLRequest(url: URL(string: base + path)!)
        request.httpMethod = method
        request.httpBody = Data(body.utf8)
        let (_, response) = try await session.data(for: request)
        return (response as? HTTPURLResponse)?.statusCode ?? 0
    }

    private func goOffline() {
        OfflineFallbackProtocol.transport = { _ in throw URLError(.notConnectedToInternet) }
    }

    func testAfterAChangeOnlineTheOfflineViewShowsTheNewState() async throws {
        let server = Server(["/rest/v1/inbox_suggestions": "[\"photo\",\"mail\"]"])
        OfflineFallbackProtocol.transport = { server.handle($0) }
        _ = try await get("inbox_suggestions?select=*")
        server.set("/rest/v1/inbox_suggestions", "[\"mail\"]")
        try await write("PATCH", "inbox_suggestions?id=eq.1")
        goOffline()
        let offlineView = try await get("inbox_suggestions?select=*")
        XCTAssertEqual(offlineView, "[\"mail\"]", "the dismissed suggestion must not come back")
    }

    func testTheChangeItselfIsPassedOnWithItsBody() async throws {
        let server = Server([:])
        OfflineFallbackProtocol.transport = { server.handle($0) }
        let status = try await write("POST", "tasks", body: "{\"title\":\"Test\"}")
        XCTAssertEqual(status, 204)
        XCTAssertEqual(server.writeBodies.map { String(bytes: $0, encoding: .utf8) }, ["{\"title\":\"Test\"}"])
    }

    func testAChangeOfOneTableLeavesTheOtherTablesAlone() async throws {
        let server = Server([:])
        OfflineFallbackProtocol.transport = { server.handle($0) }
        _ = try await get("tasks?select=*")
        _ = try await get("shopping_items?select=*")
        try await write("PATCH", "shopping_items?id=eq.1")
        XCTAssertEqual(server.readCount("/rest/v1/tasks"), 1, "tasks were not touched")
        XCTAssertEqual(server.readCount("/rest/v1/shopping_items"), 2, "the changed table is read again")
    }

    func testAChangeThatFailedChangesNothingInTheKeptAnswers() async throws {
        let server = Server([:])
        server.writeStatus = 403
        OfflineFallbackProtocol.transport = { server.handle($0) }
        _ = try await get("tasks?select=*")
        let status = try await write("DELETE", "tasks?id=eq.1")
        XCTAssertEqual(status, 403)
        XCTAssertEqual(server.readCount("/rest/v1/tasks"), 1, "nothing changed on the server, so nothing is read again")
    }

    func testAChangeWithoutNetworkFailsAndTheKeptAnswerStays() async throws {
        let server = Server(["/rest/v1/tasks": "[1]"])
        OfflineFallbackProtocol.transport = { server.handle($0) }
        _ = try await get("tasks?select=*")
        goOffline()
        do {
            try await write("DELETE", "tasks?id=eq.1")
            XCTFail("changes need network")
        } catch {
            XCTAssertTrue(error is URLError)
        }
        let kept = try await get("tasks?select=*")
        XCTAssertEqual(kept, "[1]")
    }

    func testAFunctionCallThatChangesDataRefreshesEverythingKept() async throws {
        let server = Server([:])
        OfflineFallbackProtocol.transport = { server.handle($0) }
        _ = try await get("tasks?select=*")
        _ = try await get("push_preferences?select=*")
        try await write("POST", "rpc/set_push_preference")
        XCTAssertEqual(server.readCount("/rest/v1/tasks"), 2)
        XCTAssertEqual(server.readCount("/rest/v1/push_preferences"), 2)
    }

    func testAnAnswerThatEmbedsTheChangedTableIsRefreshedToo() async throws {
        let server = Server([:])
        OfflineFallbackProtocol.transport = { server.handle($0) }
        _ = try await get("tasks?select=*,task_assignees(*)")
        try await write("DELETE", "task_assignees?task_id=eq.1")
        XCTAssertEqual(server.readCount("/rest/v1/tasks"), 2)
    }

    func testChangesOfTheLoginOrOtherServersAreNotTouched() {
        func canInit(_ method: String, _ address: String) -> Bool {
            var request = URLRequest(url: URL(string: address)!)
            request.httpMethod = method
            return OfflineFallbackProtocol.canInit(with: request)
        }
        XCTAssertTrue(canInit("POST", "https://example.supabase.co/rest/v1/tasks"))
        XCTAssertTrue(canInit("PATCH", "https://example.supabase.co/rest/v1/tasks?id=eq.1"))
        XCTAssertTrue(canInit("DELETE", "https://example.supabase.co/rest/v1/tasks?id=eq.1"))
        XCTAssertFalse(canInit("POST", "https://example.supabase.co/auth/v1/token"))
        XCTAssertFalse(canInit("POST", "https://example.supabase.co/functions/v1/text-intake"))
        XCTAssertFalse(canInit("POST", "https://other.example.com/rest/v1/tasks"))
    }
}
