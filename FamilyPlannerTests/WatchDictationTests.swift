import XCTest
@testable import FamilyPlanner

/// "I say 'Zahnarzt anrufen, morgen' into my watch, and a suggestion waits in the bell on the phone."
@MainActor
final class WatchDictationTests: XCTestCase {
    private func queue() -> WatchCommandQueue {
        let defaults = UserDefaults(suiteName: "WatchDictationTests-\(UUID().uuidString)")!
        return WatchCommandQueue(defaults: defaults)
    }

    // MARK: The message from the watch

    func testADictatedTextSurvivesTheTrip() {
        let command = WatchCommand.suggestFromText("Zahnarzt anrufen, morgen")
        XCTAssertEqual(WatchCommand(userInfo: command.userInfo), command)
    }

    func testAMessageWithoutTextIsIgnored() {
        XCTAssertNil(WatchCommand(userInfo: ["command": "suggestText"]))
        XCTAssertNil(WatchCommand(userInfo: ["command": "suggestText", "text": ""]))
        XCTAssertNil(WatchCommand(userInfo: ["command": "suggestText", "text": "   "]))
    }

    func testTheTextIsTrimmed() {
        let command = WatchCommand(userInfo: ["command": "suggestText", "text": "  Turnbeutel Freitag \n"])
        XCTAssertEqual(command, .suggestFromText("Turnbeutel Freitag"))
    }

    // MARK: What the phone does with it

    func testTheDictatedTextBecomesASuggestionInTheBell() async {
        let source = DemoDataSource()
        let inbox = InboxViewModel(source: source)
        await inbox.load()
        let before = inbox.count
        let handler = WatchCommandHandler(tasks: nil, inbox: inbox)
        let done = await handler.perform(.suggestFromText("Zahnarzt anrufen, morgen"))
        XCTAssertTrue(done)
        XCTAssertEqual(inbox.count, before + 1)
        let sent = await source.submittedTexts
        XCTAssertEqual(sent, ["Zahnarzt anrufen, morgen"])
    }

    func testAFailedTryIsKeptForLater() async {
        let source = DemoDataSource()
        await source.setTextOutcome(.fails)
        let handler = WatchCommandHandler(tasks: nil, inbox: InboxViewModel(source: source))
        let done = await handler.perform(.suggestFromText("Zahnarzt anrufen"))
        XCTAssertFalse(done)
    }

    func testATextWithNothingToDoIsNotTriedAgain() async {
        let source = DemoDataSource()
        await source.setTextOutcome(.nothingToDo)
        let handler = WatchCommandHandler(tasks: nil, inbox: InboxViewModel(source: source))
        let done = await handler.perform(.suggestFromText("Danke euch"))
        XCTAssertTrue(done)
    }

    func testTickingOffATaskStillWorksAndWaitsForTheTaskList() async {
        let inbox = InboxViewModel(source: DemoDataSource())
        let without = WatchCommandHandler(tasks: nil, inbox: inbox)
        let waiting = await without.perform(.completeTask(id: "gift"))
        XCTAssertFalse(waiting)

        let tasks = TasksViewModel(source: DemoDataSource())
        await tasks.load()
        let with = WatchCommandHandler(tasks: tasks, inbox: inbox)
        let done = await with.perform(.completeTask(id: "gift"))
        XCTAssertTrue(done)
        XCTAssertEqual(tasks.board.tasks.first { $0.id == "gift" }?.status, .done)
    }

    func testAQueuedDictationIsKeptUntilItWorks() async {
        let queue = queue()
        queue.add(.suggestFromText("Zahnarzt anrufen"))
        await queue.drain { _ in false }
        XCTAssertEqual(queue.pending, [.suggestFromText("Zahnarzt anrufen")])
        await queue.drain { _ in true }
        XCTAssertEqual(queue.pending, [])
    }
}
