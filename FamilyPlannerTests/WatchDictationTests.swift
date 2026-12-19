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

private final class RecordingNotifier: LocalNotifying {
    var messages: [(title: String, body: String)] = []
    func notify(title: String, body: String) async { messages.append((title, body)) }
}

/// "If the AI makes nothing of what I dictated, I am told, so I do not wait for nothing."
@MainActor
final class WatchDictationFeedbackTests: XCTestCase {
    private func handler(_ source: DemoDataSource, _ notifier: RecordingNotifier) -> WatchCommandHandler {
        var handler = WatchCommandHandler(tasks: nil, inbox: InboxViewModel(source: source))
        handler.notifier = notifier
        return handler
    }

    func testANothingToDoDictationIsReportedWithTheText() async {
        let source = DemoDataSource()
        await source.setTextOutcome(.nothingToDo)
        let notifier = RecordingNotifier()
        let done = await handler(source, notifier).perform(.suggestFromText("Test Satz"))
        XCTAssertTrue(done)
        XCTAssertEqual(notifier.messages.count, 1)
        XCTAssertEqual(notifier.messages.first?.title, "Diktat: nichts angelegt")
        XCTAssertTrue(notifier.messages.first?.body.contains("Test Satz") ?? false)
    }

    func testASuggestionNeedsNoMessage() async {
        let notifier = RecordingNotifier()
        let done = await handler(DemoDataSource(), notifier).perform(.suggestFromText("Zahnarzt Donnerstag 15 Uhr"))
        XCTAssertTrue(done)
        XCTAssertTrue(notifier.messages.isEmpty)
    }

    func testAFailingServerSendsNoMessageBecauseItIsTriedAgain() async {
        let source = DemoDataSource()
        await source.setTextOutcome(.fails)
        let notifier = RecordingNotifier()
        let done = await handler(source, notifier).perform(.suggestFromText("Zahnarzt"))
        XCTAssertFalse(done)
        XCTAssertTrue(notifier.messages.isEmpty)
    }

    func testALongTextIsShortenedInTheMessage() async {
        let source = DemoDataSource()
        await source.setTextOutcome(.nothingToDo)
        let notifier = RecordingNotifier()
        _ = await handler(source, notifier).perform(.suggestFromText(String(repeating: "a", count: 500)))
        XCTAssertLessThan(notifier.messages.first?.body.count ?? 999, 200)
    }
}
