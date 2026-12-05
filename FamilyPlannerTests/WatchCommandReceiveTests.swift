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
