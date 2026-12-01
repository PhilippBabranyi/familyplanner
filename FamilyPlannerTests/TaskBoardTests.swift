import XCTest
@testable import FamilyPlanner

final class TaskBoardTests: XCTestCase {
    func testAdvanceMovesThroughAllStatesAndBackToOpen() {
        var board = DemoData.taskBoard
        XCTAssertEqual(board.tasks.first { $0.id == "gift" }?.status, .open)
        board.advance("gift")
        XCTAssertEqual(board.tasks.first { $0.id == "gift" }?.status, .doing)
        board.advance("gift")
        XCTAssertEqual(board.tasks.first { $0.id == "gift" }?.status, .done)
        board.advance("gift")
        XCTAssertEqual(board.tasks.first { $0.id == "gift" }?.status, .open)
    }

    func testCountsFollowTheMovedTask() {
        var board = DemoData.taskBoard
        let open = board.count(in: .open)
        let doing = board.count(in: .doing)
        board.advance("dentist")
        XCTAssertEqual(board.count(in: .open), open - 1)
        XCTAssertEqual(board.count(in: .doing), doing + 1)
    }

    func testUnknownIdChangesNothing() {
        var board = DemoData.taskBoard
        let before = TaskStatus.allCases.map { board.count(in: $0) }
        board.advance("does-not-exist")
        XCTAssertEqual(TaskStatus.allCases.map { board.count(in: $0) }, before)
    }

    func testEveryTaskHasExactlyOneStatus() {
        let board = DemoData.taskBoard
        let total = TaskStatus.allCases.reduce(0) { $0 + board.count(in: $1) }
        XCTAssertEqual(total, board.tasks.count)
    }
}

final class TaskFilterTests: XCTestCase {
    private func task(_ id: String, _ assignee: String?, _ status: TaskStatus = .open) -> TaskItem {
        TaskItem(id: id, title: id, assignee: assignee, due: "heute", status: status)
    }

    func testFilterByPersonOnlyListsTheirTasks() {
        let board = TaskBoard(tasks: [task("a", "Alex"), task("b", "Sam"), task("c", nil)])
        XCTAssertEqual(board.tasks(in: .open, matching: .person("Sam")).map(\.id), ["b"])
    }

    func testNobodyFilterListsOnlyUnassignedTasks() {
        let board = TaskBoard(tasks: [task("a", "Alex"), task("c", nil)])
        XCTAssertEqual(board.tasks(in: .open, matching: .nobody).map(\.id), ["c"])
    }

    func testUnassignedTasksComeFirstBecauseTheyNeedAnOwner() {
        let board = TaskBoard(tasks: [task("a", "Alex"), task("b", "Sam"), task("c", nil)])
        XCTAssertEqual(board.tasks(in: .open).map(\.id), ["c", "a", "b"])
    }

    func testCountsFollowTheFilterAndStatus() {
        let board = TaskBoard(tasks: [task("a", "Alex"), task("b", "Alex", .done), task("c", "Sam")])
        XCTAssertEqual(board.count(in: .open, matching: .person("Alex")), 1)
        XCTAssertEqual(board.count(in: .done, matching: .person("Alex")), 1)
        XCTAssertEqual(board.count(in: .open, matching: .everyone), 2)
    }

    func testOfferedFiltersListPeopleAndNobodyOnlyWhenTheyHaveTasks() {
        let withNobody = TaskBoard(tasks: [task("a", "Sam"), task("b", "Alex"), task("c", nil)])
        XCTAssertEqual(withNobody.filters, [.everyone, .person("Alex"), .person("Sam"), .nobody])
        let assignedOnly = TaskBoard(tasks: [task("a", "Alex")])
        XCTAssertEqual(assignedOnly.filters, [.everyone, .person("Alex")])
    }
}
