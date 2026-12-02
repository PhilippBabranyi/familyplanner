import XCTest
@testable import FamilyPlanner

/// "If the alarm is set for the person, a small alarm symbol shows on the entry."
final class AlarmBadgeTests: XCTestCase {
    private func task(
        alarm: Int? = 60, time: String? = "09:00", member: String? = "alex", status: TaskStatus = .open
    ) -> TaskItem {
        TaskItem(
            id: "t", title: "Dentist", assignee: "Alex", assigneeId: member, dueOn: "2026-12-04", dueTime: time,
            due: "bis 4.12.", status: status, alarmMinutes: alarm
        )
    }

    func testTaskWithAlarmTimeAndAccountShowsTheSymbol() {
        XCTAssertTrue(task().ringsAlarm)
    }

    func testTaskWithoutAlarmShowsNoSymbol() {
        XCTAssertFalse(task(alarm: nil).ringsAlarm)
    }

    func testTaskWithoutTimeCannotRingSoShowsNoSymbol() {
        XCTAssertFalse(task(time: nil).ringsAlarm)
    }

    func testTaskForAChildWithoutPhoneShowsNoSymbol() {
        XCTAssertFalse(task(member: "person:kid").ringsAlarm)
        XCTAssertFalse(task(member: nil).ringsAlarm)
    }

    func testFinishedTaskNoLongerRingsSoShowsNoSymbol() {
        XCTAssertFalse(task(status: .done).ringsAlarm)
    }

    func testWeekEntryShowsTheSymbolOnlyWhileTheAlarmWillRing() {
        var entry = WeekItem(id: "w", time: .at(9, 0), title: "Dentist", assigneeId: "alex", alarmMinutes: 60)
        XCTAssertTrue(entry.ringsAlarm)
        entry.isDone = true
        XCTAssertFalse(entry.ringsAlarm)
        entry.isDone = false
        entry.alarmMinutes = nil
        XCTAssertFalse(entry.ringsAlarm)
    }
}
