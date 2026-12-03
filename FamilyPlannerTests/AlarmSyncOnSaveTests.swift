import XCTest
@testable import FamilyPlanner

/// "When I save a task with an alarm, the alarm is set right away, not when I open the app next time."
@MainActor
final class AlarmSyncOnSaveTests: XCTestCase {
    private func draft(_ title: String) -> TaskDraft {
        TaskDraft(id: nil, title: title, assigneeId: nil, dueOn: nil, cashCents: nil)
    }

    func testSavingATaskTellsTheWeekToReloadSoTheAlarmIsSet() async {
        let model = TasksViewModel(source: DemoDataSource())
        var told = 0
        model.afterChange = { told += 1 }
        let saved = await model.save(draft("Alex weckt Sam"))
        XCTAssertTrue(saved)
        XCTAssertEqual(told, 1)
    }

    func testDeletingATaskTellsTheWeekSoItsAlarmIsRemoved() async {
        let model = TasksViewModel(source: DemoDataSource())
        await model.load()
        var told = 0
        model.afterChange = { told += 1 }
        let id = model.board.tasks.first?.id ?? ""
        _ = await model.delete(id: id)
        XCTAssertEqual(told, 1)
    }

    func testAFailedSaveChangesNothingSoNobodyIsTold() async {
        let model = TasksViewModel(source: ReadOnlySource())
        var told = 0
        model.afterChange = { told += 1 }
        let saved = await model.save(draft("Geht nicht"))
        XCTAssertFalse(saved)
        XCTAssertEqual(told, 0)
    }
}
