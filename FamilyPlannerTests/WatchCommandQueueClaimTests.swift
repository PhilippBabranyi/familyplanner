import XCTest
@testable import FamilyPlanner

private final class Calls: @unchecked Sendable {
    private let lock = NSLock()
    private var texts: [String] = []
    func record(_ command: WatchCommand) { lock.withLock { texts.append("\(command.userInfo)") } }
    var count: Int { lock.withLock { texts.count } }
}

/// "I dictated one sentence and got the suggestions three times." Several places work off the watch queue (when
/// the command arrives, when the app opens, after sign-in); while one of them is still waiting for the AI, no
/// other may take the same command.
final class WatchCommandQueueClaimTests: XCTestCase {
    private func makeQueue() -> WatchCommandQueue {
        let defaults = UserDefaults(suiteName: "queue-" + UUID().uuidString)!
        return WatchCommandQueue(defaults: defaults)
    }

    private let dictation = WatchCommand.suggestFromText("Zahnarzt morgen um 9:30 Uhr mit Zahnbürste?")

    func testTwoDrainsAtTheSameTimeHandleACommandOnlyOnce() async {
        let queue = makeQueue()
        queue.add(dictation)
        let calls = Calls()
        async let first: Void = queue.drain { command in
            calls.record(command)
            try? await Task.sleep(nanoseconds: 300_000_000)
            return true
        }
        async let second: Void = queue.drain { command in
            calls.record(command)
            try? await Task.sleep(nanoseconds: 300_000_000)
            return true
        }
        _ = await (first, second)
        XCTAssertEqual(calls.count, 1, "the AI must read the dictation once, not once per drain")
        XCTAssertTrue(queue.pending.isEmpty)
    }

    func testThreeDrainsAtTheSameTimeStillHandleItOnce() async {
        let queue = makeQueue()
        queue.add(dictation)
        let calls = Calls()
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<3 {
                group.addTask {
                    await queue.drain { command in
                        calls.record(command)
                        try? await Task.sleep(nanoseconds: 200_000_000)
                        return true
                    }
                }
            }
        }
        XCTAssertEqual(calls.count, 1)
    }

    func testAFailedCommandCanBeTriedAgainByTheNextDrain() async {
        let queue = makeQueue()
        queue.add(dictation)
        let calls = Calls()
        await queue.drain { command in
            calls.record(command)
            return false
        }
        XCTAssertEqual(queue.pending.count, 1, "kept, because the server could not be reached")
        await queue.drain { command in
            calls.record(command)
            return true
        }
        XCTAssertEqual(calls.count, 2)
        XCTAssertTrue(queue.pending.isEmpty)
    }

    func testTwoDifferentCommandsAreBothHandledEvenWhenDrainsOverlap() async {
        let queue = makeQueue()
        queue.add(dictation)
        queue.add(.suggestFromText("Geschenk für Oma besorgen"))
        let calls = Calls()
        async let first: Void = queue.drain { command in
            calls.record(command)
            try? await Task.sleep(nanoseconds: 300_000_000)
            return true
        }
        async let second: Void = queue.drain { command in
            calls.record(command)
            try? await Task.sleep(nanoseconds: 300_000_000)
            return true
        }
        _ = await (first, second)
        XCTAssertEqual(calls.count, 2, "each command once")
        XCTAssertTrue(queue.pending.isEmpty)
    }

    func testACommandThatArrivesWhileADrainRunsIsNotLost() async {
        let queue = makeQueue()
        queue.add(dictation)
        let later = WatchCommand.suggestFromText("Milch kaufen")
        await queue.drain { _ in
            queue.add(later)
            return true
        }
        XCTAssertEqual(queue.pending, [later])
    }
}
