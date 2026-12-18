import XCTest
@testable import FamilyPlanner

/// "I dictated on the watch and nothing showed up in the bell." A command from the watch must survive when nobody
/// is there to handle it (the app was started in the background, no screen yet).
@MainActor
final class WatchCommandReceiveTests: XCTestCase {
    private func queue() -> WatchCommandQueue {
        let defaults = UserDefaults(suiteName: "watch-receive-\(UUID().uuidString)")!
        return WatchCommandQueue(defaults: defaults)
    }

    func testACommandIsKeptWhenNobodyHandlesItYet() async {
        let queue = queue()
        let connection = WatchConnection.shared
        connection.onCommand = nil
        await connection.receive(WatchCommand.suggestFromText("Zahnarzt Donnerstag 15 Uhr").userInfo, queue: queue)
        XCTAssertEqual(queue.pending, [.suggestFromText("Zahnarzt Donnerstag 15 Uhr")])
    }

    func testSomethingThatIsNoCommandIsIgnored() async {
        let queue = queue()
        await WatchConnection.shared.receive(["command": "unknown"], queue: queue)
        XCTAssertTrue(queue.pending.isEmpty)
    }

    func testTheHandlerGetsTheCommandToo() async {
        let queue = queue()
        let connection = WatchConnection.shared
        var seen: [WatchCommand] = []
        connection.onCommand = { seen.append($0) }
        await connection.receive(WatchCommand.completeTask(id: "t1").userInfo, queue: queue)
        connection.onCommand = nil
        XCTAssertEqual(seen, [.completeTask(id: "t1")])
    }
}

/// "I dictate on the watch with the phone in my pocket: the suggestion appears without opening the app."
@MainActor
final class WatchDictationWithoutScreenTests: XCTestCase {
    private struct StubAuth: AuthBackend {
        var hasSession: Bool
        func restoreSession() async -> Bool { hasSession }
        func signIn(email: String, password: String) async throws {}
        func signOut() async {}
    }

    private func queue() -> WatchCommandQueue {
        WatchCommandQueue(defaults: UserDefaults(suiteName: "watch-dictation-\(UUID().uuidString)")!)
    }

    func testADictatedTextBecomesASuggestionWithoutAScreen() async {
        let queue = queue()
        queue.add(.suggestFromText("Zahnarzt Donnerstag 15 Uhr"))
        let source = DemoDataSource()
        await BackgroundRefresh.drainCommands(
            auth: AuthModel(backend: StubAuth(hasSession: true)), source: source, queue: queue, badge: nil
        )
        let sent = await source.submittedTexts
        XCTAssertEqual(sent, ["Zahnarzt Donnerstag 15 Uhr"])
        XCTAssertTrue(queue.pending.isEmpty)
    }

    func testNobodySignedInKeepsTheTextForLater() async {
        let queue = queue()
        queue.add(.suggestFromText("Zahnarzt"))
        let source = DemoDataSource()
        await BackgroundRefresh.drainCommands(
            auth: AuthModel(backend: StubAuth(hasSession: false)), source: source, queue: queue, badge: nil
        )
        let sent = await source.submittedTexts
        XCTAssertTrue(sent.isEmpty)
        XCTAssertEqual(queue.pending, [.suggestFromText("Zahnarzt")])
    }

    func testAFailingServerKeepsTheTextForANewTry() async {
        let queue = queue()
        queue.add(.suggestFromText("Zahnarzt"))
        let source = DemoDataSource()
        await source.setTextOutcome(.fails)
        await BackgroundRefresh.drainCommands(
            auth: AuthModel(backend: StubAuth(hasSession: true)), source: source, queue: queue, badge: nil
        )
        XCTAssertEqual(queue.pending, [.suggestFromText("Zahnarzt")])
    }

    func testTickingATaskWaitsForTheScreen() async {
        let queue = queue()
        queue.add(.completeTask(id: "t1"))
        await BackgroundRefresh.drainCommands(
            auth: AuthModel(backend: StubAuth(hasSession: true)), source: DemoDataSource(), queue: queue, badge: nil
        )
        XCTAssertEqual(queue.pending, [.completeTask(id: "t1")])
    }

    func testWithoutAScreenTheConnectionWorksOffTheQueue() async {
        let connection = WatchConnection.shared
        connection.onCommand = nil
        var drained = 0
        BackgroundRefresh.commandDrain = { drained += 1 }
        defer { BackgroundRefresh.commandDrain = nil }
        await connection.receive(WatchCommand.suggestFromText("Zahnarzt").userInfo, queue: queue())
        XCTAssertEqual(drained, 1)
    }

    func testWithAScreenTheScreenHandlesItAndNothingIsDrainedTwice() async {
        let connection = WatchConnection.shared
        var drained = 0
        BackgroundRefresh.commandDrain = { drained += 1 }
        connection.onCommand = { _ in }
        defer {
            connection.onCommand = nil
            BackgroundRefresh.commandDrain = nil
        }
        await connection.receive(WatchCommand.suggestFromText("Zahnarzt").userInfo, queue: queue())
        XCTAssertEqual(drained, 0)
    }

    func testACommandThatArrivesWhileDrainingIsNotLost() async {
        let queue = queue()
        queue.add(.suggestFromText("Erster"))
        await queue.drain { _ in
            queue.add(.suggestFromText("Zweiter"))
            return true
        }
        XCTAssertEqual(queue.pending, [.suggestFromText("Zweiter")])
    }
}
