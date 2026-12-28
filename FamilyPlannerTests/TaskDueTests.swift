import XCTest
@testable import FamilyPlanner

/// "What is overdue is at the top and says so in red. All tasks look alike."
final class TaskDueTests: XCTestCase {
    /// Tuesday, 24 November 2026.
    private let today = "2026-11-24"

    private func task(
        _ id: String = "t", dueOn: String? = nil, time: String? = nil, assignee: String? = "Alex",
        status: TaskStatus = .open
    ) -> TaskItem {
        TaskItem(
            id: id, title: id, assignee: assignee, assigneeId: assignee, dueOn: dueOn, dueTime: time,
            due: DueText.make(from: dueOn), status: status
        )
    }

    private func words(_ dueOn: String?, _ time: String? = nil) -> String {
        TaskDue(task(dueOn: dueOn, time: time), today: today).text
    }

    // MARK: The words

    func testWhatIsLateSaysSinceWhen() {
        XCTAssertEqual(words("2026-11-23"), "überfällig seit gestern")
        XCTAssertEqual(words("2026-11-20"), "überfällig seit Freitag")
        XCTAssertEqual(words("2026-11-18"), "überfällig seit Mittwoch")
        XCTAssertEqual(words("2026-11-17"), "überfällig seit 17.11.", "a weekday would be last week's or today's")
        XCTAssertTrue(TaskDue(task(dueOn: "2026-11-23"), today: today).isOverdue)
    }

    func testTheNextDaysHaveNames() {
        XCTAssertEqual(words("2026-11-24"), "heute")
        XCTAssertEqual(words("2026-11-25"), "morgen")
        XCTAssertEqual(words("2026-11-27"), "bis Freitag")
        XCTAssertEqual(words("2026-11-30"), "bis Montag")
        XCTAssertEqual(words("2026-12-01"), "bis 1.12.", "the same weekday in a week needs its date")
        XCTAssertFalse(TaskDue(task(dueOn: today), today: today).isOverdue, "today is not late yet")
    }

    func testATimeIsSaidToo() {
        XCTAssertEqual(words("2026-11-24", "09:00"), "heute bis 09:00 Uhr")
        XCTAssertEqual(words("2026-11-25", "09:00"), "morgen bis 09:00 Uhr")
        XCTAssertEqual(words("2026-11-27", "09:00"), "bis Freitag, 09:00 Uhr")
        XCTAssertEqual(words("2026-12-10", "09:00"), "bis 10.12., 09:00 Uhr")
    }

    func testWithoutADateNothingIsLate() {
        XCTAssertEqual(words(nil), "ohne Datum")
        XCTAssertFalse(TaskDue(task(), today: today).isOverdue)
        XCTAssertFalse(TaskDue(task(dueOn: "kaputt"), today: today).isOverdue)
    }

    func testTheTurnOfTheYearIsNoProblem() {
        let late = TaskDue(task(dueOn: "2026-12-31"), today: "2027-01-01")
        XCTAssertEqual(late.text, "überfällig seit gestern")
    }

    // MARK: The order

    func testWhatIsLateIsAtTheTopAndWhatHasNoDateAtTheEnd() {
        let tasks = [
            task("none"), task("friday", dueOn: "2026-11-27"), task("late", dueOn: "2026-11-20"),
            task("today", dueOn: today), task("todayAtNine", dueOn: today, time: "09:00"),
            task("none2"), task("later", dueOn: "2027-01-05")
        ]
        let order = ["late", "todayAtNine", "today", "friday", "later", "none", "none2"]
        XCTAssertEqual(TaskBoard(tasks: tasks).runningLanes(me: nil).first?.tasks.map(\.id), order)
    }

    func testNewTasksAreInTheSameOrder() {
        let board = TaskBoard(tasks: [
            task("none", assignee: nil), task("late", dueOn: "2026-11-20", assignee: nil),
            task("soon", dueOn: "2026-11-25", assignee: nil)
        ])
        XCTAssertEqual(board.newTasks.map(\.id), ["late", "soon", "none"])
    }

    // MARK: The line

    func testTheLineSaysWhatIsLateInRedAndTheRestBehindIt() {
        var late = task(dueOn: "2026-11-20")
        late.cashCents = 500
        late.note = "Formular mitbringen"
        let look = EntryLook(late, today: today)
        XCTAssertEqual(look.alert, "überfällig seit Freitag")
        XCTAssertEqual(look.detail, "5 € · Formular mitbringen")
        XCTAssertFalse(look.showsPerson, "the person is in the heading")
    }

    func testTheLineOfATaskInTimeHasNoRed() {
        let look = EntryLook(task(dueOn: "2026-11-27"), today: today)
        XCTAssertNil(look.alert)
        XCTAssertEqual(look.detail, "bis Freitag")
    }

    func testAFinishedTaskIsNotLateAnymore() {
        let look = EntryLook(task(dueOn: "2026-11-20", status: .done), today: today, showsPerson: true)
        XCTAssertNil(look.alert)
        XCTAssertNil(look.detail)
        XCTAssertTrue(look.isTicked)
        XCTAssertTrue(look.showsPerson)
        let nobody = EntryLook(task(assignee: nil, status: .done), today: today, showsPerson: true)
        XCTAssertFalse(nobody.showsPerson, "no picture of the whole family for nobody")
    }

    // MARK: Who does it

    func testUpToThreePeopleHaveAButtonOfTheirOwn() {
        let people = TaskPeople([
            Member(id: "person:kim", name: "Kim"), Member(id: "A", name: "Alex"), Member(id: "S", name: "Sam")
        ])
        XCTAssertEqual(people.buttons.map(\.name), ["Alex", "Sam", "Kim"], "who has a phone comes first")
        XCTAssertTrue(people.others.isEmpty)
    }

    func testWithMorePeopleTheOthersAreBehindTheDots() {
        let people = TaskPeople(DemoData.members)
        XCTAssertEqual(people.buttons.map(\.name), ["Alex", "Sam"])
        XCTAssertEqual(people.others.map(\.name), ["Haushaltshilfe", "Kim"], "nobody is missing")
    }
}
