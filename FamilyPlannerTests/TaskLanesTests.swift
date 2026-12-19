import XCTest
@testable import FamilyPlanner

/// "Neu is what nobody has yet. Läuft is what somebody has. As soon as a person is chosen, it runs."
final class TaskLanesTests: XCTestCase {
    private func task(
        _ id: String, _ assignee: String?, _ status: TaskStatus = .open, series: String? = nil, dueOn: String? = nil
    ) -> TaskItem {
        var item = TaskItem(id: id, title: id, assignee: assignee, assigneeId: assignee, due: "heute", status: status)
        item.seriesId = series
        item.dueOn = dueOn
        return item
    }

    func testNewHoldsOnlyTasksNobodyHasYet() {
        let board = TaskBoard(tasks: [
            task("a", nil), task("b", "Alex"), task("c", nil, .doing), task("d", nil, .done)
        ])
        // A task without a person is new, whatever its old status.
        XCTAssertEqual(board.newTasks.map(\.id), ["a", "c"])
    }

    func testATaskWithAPersonRunsWhateverItsOldStatus() {
        let board = TaskBoard(tasks: [task("a", "Alex", .open), task("b", "Alex", .doing)])
        XCTAssertEqual(board.newTasks.count, 0)
        XCTAssertEqual(board.runningLanes(me: nil).flatMap { $0.tasks.map(\.id) }, ["a", "b"])
    }

    func testFinishedTasksAreInNeitherNewNorRunning() {
        let board = TaskBoard(tasks: [task("a", "Alex", .done), task("b", nil, .done)])
        XCTAssertEqual(board.newTasks.count, 0)
        XCTAssertEqual(board.runningLanes(me: nil).count, 0)
        XCTAssertEqual(board.tasks(in: .done).count, 2)
    }

    func testEachTaskIsInExactlyOneLane() {
        let tasks = [task("a", nil), task("b", "Sam"), task("c", "Alex", .doing), task("d", "Alex", .done)]
        XCTAssertEqual(tasks.map(\.lane), [.new, .running, .running, .done])
    }

    func testMyOwnListComesFirstThenTheOthersByName() {
        let board = TaskBoard(tasks: [task("1", "Sam"), task("2", "Alex"), task("3", "Kim"), task("4", "Sam")])
        XCTAssertEqual(board.runningLanes(me: "Sam").map(\.name), ["Sam", "Alex", "Kim"])
        XCTAssertEqual(board.runningLanes(me: "Sam").first?.tasks.map(\.id), ["1", "4"])
        XCTAssertEqual(board.runningLanes(me: "Kim").map(\.name), ["Kim", "Alex", "Sam"])
    }

    func testWithoutAKnownMeTheListsAreInAlphabeticalOrder() {
        let board = TaskBoard(tasks: [task("1", "Sam"), task("2", "Alex"), task("3", "Kim")])
        XCTAssertEqual(board.runningLanes(me: nil).map(\.name), ["Alex", "Kim", "Sam"])
        // Somebody without tasks gets no list of their own.
        XCTAssertEqual(board.runningLanes(me: "Pat").map(\.name), ["Alex", "Kim", "Sam"])
    }

    func testTasksOfALaterSeriesWeekAreNotListedInAnyLane() {
        var board = TaskBoard(tasks: [
            task("soon", nil, series: "s", dueOn: "2026-12-20"),
            task("later", nil, series: "s", dueOn: "2027-02-01"),
            task("soon2", "Alex", series: "s", dueOn: "2026-12-21"),
            task("later2", "Alex", series: "s", dueOn: "2027-02-02")
        ])
        board.shownUntil = "2026-12-26"
        XCTAssertEqual(board.newTasks.map(\.id), ["soon"])
        XCTAssertEqual(board.runningLanes(me: nil).flatMap { $0.tasks.map(\.id) }, ["soon2"])
    }

    func testCompletingATaskTakesItOutOfItsListAndMarksItDone() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var board = TaskBoard(tasks: [task("a", "Alex"), task("b", "Alex")])
        board.complete("a", at: now)
        XCTAssertEqual(board.runningLanes(me: "Alex").first?.tasks.map(\.id), ["b"])
        XCTAssertEqual(board.tasks.first { $0.id == "a" }?.status, .done)
        XCTAssertEqual(board.tasks.first { $0.id == "a" }?.doneAt, now)
        board.complete("missing", at: now)
        XCTAssertEqual(board.tasks.count, 2)
    }

    func testReopeningPutsATaskBackOnItsPersonsListOrIntoNew() {
        var board = TaskBoard(tasks: [task("mine", "Alex", .done), task("orphan", nil, .done)])
        board.advance("mine")
        board.advance("orphan")
        XCTAssertEqual(board.runningLanes(me: nil).flatMap { $0.tasks.map(\.id) }, ["mine"])
        XCTAssertEqual(board.newTasks.map(\.id), ["orphan"])
    }

    func testNothingNewHasItsOwnFriendlyText() {
        XCTAssertFalse(EmptyTexts.noNewTasks.isEmpty)
        XCTAssertNotEqual(EmptyTexts.noNewTasks, EmptyTexts.noTasks(in: .open))
    }
}

/// "A list I have folded stays folded the next time. Everything is open to begin with."
final class LaneFoldingTests: XCTestCase {
    private func defaults() -> UserDefaults {
        let suite = "lane-folding-\(UUID().uuidString)"
        let store = UserDefaults(suiteName: suite)!
        addTeardownBlock { store.removePersistentDomain(forName: suite) }
        return store
    }

    func testEveryListIsOpenToBeginWith() {
        let folding = LaneFolding(defaults: defaults())
        XCTAssertFalse(folding.isCollapsed("Alex"))
        XCTAssertFalse(folding.isCollapsed("Sam"))
    }

    func testFoldingOnePersonLeavesTheOthersOpen() {
        var folding = LaneFolding(defaults: defaults())
        folding.toggle("Sam")
        XCTAssertTrue(folding.isCollapsed("Sam"))
        XCTAssertFalse(folding.isCollapsed("Alex"))
    }

    func testToggleTwiceOpensItAgain() {
        var folding = LaneFolding(defaults: defaults())
        folding.toggle("Sam")
        folding.toggle("Sam")
        XCTAssertFalse(folding.isCollapsed("Sam"))
    }

    func testTheChoiceIsRememberedAfterARestart() {
        let store = defaults()
        var first = LaneFolding(defaults: store)
        first.toggle("Sam")
        let second = LaneFolding(defaults: store)
        XCTAssertTrue(second.isCollapsed("Sam"))
        XCTAssertFalse(second.isCollapsed("Alex"))
    }
}

/// Choosing a person for a new task starts it. The rest of the task stays as it was.
@MainActor
final class AssignNewTaskTests: XCTestCase {
    private func model(with drafts: [TaskDraft] = []) async -> TasksViewModel {
        let model = TasksViewModel(source: DemoDataSource())
        for draft in drafts { _ = await model.save(draft) }
        await model.load()
        return model
    }

    private func draft(_ title: String, assignee: String? = nil) -> TaskDraft {
        TaskDraft(
            id: nil, title: title, assigneeId: assignee, dueOn: "2026-12-22", cashCents: 300, dueTime: "09:30",
            alarmMinutes: 15, source: nil, note: "Tonne links"
        )
    }

    private func id(of title: String, in model: TasksViewModel) -> String {
        model.board.tasks.first { $0.title == title }?.id ?? ""
    }

    func testAChosenPersonStartsTheTaskOnTheirList() async {
        let model = await model(with: [draft("Altglas wegbringen")])
        XCTAssertTrue(model.board.newTasks.contains { $0.title == "Altglas wegbringen" })
        let assigned = await model.assign(id(of: "Altglas wegbringen", in: model), to: "Sam")
        XCTAssertTrue(assigned)
        XCTAssertFalse(model.board.newTasks.contains { $0.title == "Altglas wegbringen" })
        let lane = model.runningLanes.first { $0.name == "Sam" }
        XCTAssertTrue(lane?.tasks.contains { $0.title == "Altglas wegbringen" } ?? false)
    }

    func testChoosingAPersonKeepsDateCashNoteAndAlarm() async {
        let model = await model(with: [draft("Altglas wegbringen")])
        _ = await model.assign(id(of: "Altglas wegbringen", in: model), to: "Sam")
        let task = model.board.tasks.first { $0.title == "Altglas wegbringen" }
        XCTAssertEqual(task?.dueOn, "2026-12-22")
        XCTAssertEqual(task?.dueTime, "09:30")
        XCTAssertEqual(task?.cashCents, 300)
        XCTAssertEqual(task?.note, "Tonne links")
        XCTAssertEqual(task?.alarmMinutes, 15)
        XCTAssertEqual(task?.assigneeId, "Sam")
    }

    func testATaskCreatedWithAPersonIsRunningFromTheStart() async {
        let model = await model(with: [draft("Kuchen einpacken", assignee: "Alex")])
        XCTAssertFalse(model.board.newTasks.contains { $0.title == "Kuchen einpacken" })
        XCTAssertTrue(model.runningLanes.contains { $0.tasks.contains { $0.title == "Kuchen einpacken" } })
    }

    func testTakingThePersonAwaySendsTheTaskBackToNew() async {
        let model = await model(with: [draft("Kuchen einpacken", assignee: "Alex")])
        var edited = draft("Kuchen einpacken", assignee: nil)
        edited.id = id(of: "Kuchen einpacken", in: model)
        _ = await model.save(edited)
        XCTAssertTrue(model.board.newTasks.contains { $0.title == "Kuchen einpacken" })
    }

    func testMyOwnListIsFirstOnTheScreen() async {
        let model = await model()
        XCTAssertEqual(model.myName, "Alex")
        XCTAssertEqual(model.runningLanes.map(\.name), ["Alex", "Haushaltshilfe", "Sam"])
    }

    func testFinishingATaskMovesItToDone() async {
        let model = await model()
        await model.complete("gift")
        XCTAssertEqual(model.board.tasks.first { $0.id == "gift" }?.status, .done)
        XCTAssertFalse(model.runningLanes.contains { $0.tasks.contains { $0.id == "gift" } })
    }

    func testAnUnknownTaskCannotBeAssigned() async {
        let model = await model()
        let assigned = await model.assign("does-not-exist", to: "Sam")
        XCTAssertFalse(assigned)
    }
}
