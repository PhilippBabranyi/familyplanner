import XCTest
@testable import FamilyPlanner

/// A task with a date belongs on its day in the week view, so that it is seen when scrolling through the weeks.
final class TasksInWeekTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()
    /// Week of Monday 30 November to Sunday 6 December 2026.
    private var weekStart: Date { WeekBuilder.date(fromISO: "2026-11-30", calendar: calendar) ?? Date() }

    private func task(
        _ id: String, due: String?, time: String? = nil, status: TaskStatus = .open, cash: Int? = nil
    ) -> TaskItem {
        TaskItem(
            id: id, title: "Task \(id)", assignee: "Sam", dueOn: due, dueTime: time, due: "", status: status,
            cashCents: cash
        )
    }

    private func plan(_ tasks: [TaskItem]) -> WeekPlan {
        WeekBuilder.plan(data: CalendarData(datedTasks: tasks), weekStart: weekStart, calendar: calendar)
    }

    func testATaskAppearsOnItsDay() {
        let week = plan([task("a", due: "2026-12-01")])
        XCTAssertEqual(week.items(on: .tuesday).map(\.title), ["Task a"])
        XCTAssertEqual(week.items(on: .tuesday).first?.taskId, "a")
        XCTAssertTrue(week.items(on: .monday).isEmpty)
    }

    func testATaskOutsideTheWeekIsNotShown() {
        let week = plan([task("early", due: "2026-11-29"), task("late", due: "2026-12-07")])
        for day in Weekday.allCases { XCTAssertTrue(week.items(on: day).isEmpty) }
    }

    func testATaskWithoutADateIsNotShown() {
        let week = plan([task("nodate", due: nil)])
        for day in Weekday.allCases { XCTAssertTrue(week.items(on: day).isEmpty) }
    }

    func testATaskWithATimeIsSortedAmongTheItems() {
        let item = StoredCalendarItem(
            id: "i", title: "Dentist", note: nil, startsOn: "2026-12-01", time: .at(10, 0), weekdays: [],
            repeatUntil: nil, skipHolidays: false, assignee: nil, cashCents: nil
        )
        let data = CalendarData(
            items: [item], datedTasks: [task("t", due: "2026-12-01", time: "08:30"), task("u", due: "2026-12-01")]
        )
        let week = WeekBuilder.plan(data: data, weekStart: weekStart, calendar: calendar)
        XCTAssertEqual(week.items(on: .tuesday).map(\.title), ["Task u", "Task t", "Dentist"])
        XCTAssertEqual(week.items(on: .tuesday).map(\.hasTime), [false, true, true])
    }

    func testADoneTaskIsMarkedAsDone() {
        let week = plan([task("d", due: "2026-12-02", status: .done)])
        XCTAssertEqual(week.items(on: .wednesday).first?.isDone, true)
    }

    func testTheCashOfATaskCountsForTheDay() {
        let week = plan([task("c", due: "2026-12-03", cash: 500)])
        XCTAssertEqual(week.cashNeededCents(on: .thursday), 500)
    }
}
