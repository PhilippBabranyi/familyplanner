import XCTest
@testable import FamilyPlanner

private struct StubAuth: AuthBackend {
    var hasSession: Bool
    func restoreSession() async -> Bool { hasSession }
    func signIn(email: String, password: String) async throws {}
    func signOut() async {}
}

private final class RecordingSender: WatchContextSending {
    var sent: [Data] = []
    func send(_ data: Data) { sent.append(data) }
}

/// "When a push wakes the phone, the watch gets the current plan, even though I have not opened the app."
@MainActor
final class BackgroundRefreshTests: XCTestCase {
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    private struct Outcome {
        let done: Bool
        let sender: RecordingSender
        let widgetReloads: Int
    }

    private func run(signedIn: Bool, source: FamilyDataSource = DemoDataSource()) async throws -> Outcome {
        let sender = RecordingSender()
        var reloads = 0
        let auth = AuthModel(backend: StubAuth(hasSession: signedIn))
        let done = await BackgroundRefresh.refresh(
            auth: auth, source: source, scheduler: nil, sender: sender,
            widgetStore: SnapshotStore(directory: try folder()), reloadWidgets: { reloads += 1 }
        )
        return Outcome(done: done, sender: sender, widgetReloads: reloads)
    }

    func testASignedInPhoneSendsTheWeekToTheWatchAndTheWidget() async throws {
        let result = try await run(signedIn: true)
        XCTAssertTrue(result.done)
        XCTAssertEqual(result.sender.sent.count, 1)
        XCTAssertEqual(result.widgetReloads, 1)
        let snapshot = try JSONDecoder().decode(TodaySnapshot.self, from: try XCTUnwrap(result.sender.sent.first))
        XCTAssertFalse(snapshot.dayTitle.isEmpty)
    }

    func testNobodySignedInSendsNothing() async throws {
        let result = try await run(signedIn: false)
        XCTAssertFalse(result.done)
        XCTAssertTrue(result.sender.sent.isEmpty)
        XCTAssertEqual(result.widgetReloads, 0)
    }

    func testAnAlreadySignedInAppIsNotAskedAgain() async throws {
        let auth = AuthModel(backend: StubAuth(hasSession: false))
        await auth.start()
        XCTAssertEqual(auth.state, .signedOut)
        let sender = RecordingSender()
        let done = await BackgroundRefresh.refresh(
            auth: auth, source: DemoDataSource(), scheduler: nil, sender: sender,
            widgetStore: SnapshotStore(directory: try folder()), reloadWidgets: {}
        )
        XCTAssertFalse(done)
        XCTAssertTrue(sender.sent.isEmpty)
    }

    func testAFailingLoadSendsNothingAndDoesNotCrash() async throws {
        let result = try await run(signedIn: true, source: FailingSource(error: URLError(.notConnectedToInternet)))
        XCTAssertTrue(result.sender.sent.isEmpty)
    }
}
