import XCTest
@testable import FamilyPlanner

/// "The form of a task works like the one of an appointment: what, until when, who. Everything else can wait."
final class TaskFormTests: XCTestCase {
    /// Tuesday, 24 November 2026.
    private let today = FormDates.date(fromISO: "2026-11-24") ?? Date()

    func testANewTaskNeedsOnlyItsName() {
        var form = TaskForm(today: today)
        XCTAssertFalse(form.canSave)
        form.title = "   "
        XCTAssertFalse(form.canSave, "blanks are no name")
        form.title = "Fahrrad reparieren"
        XCTAssertTrue(form.canSave)
        let draft = form.draft(id: nil, source: nil)
        XCTAssertNil(draft.dueOn)
        XCTAssertNil(draft.dueTime)
        XCTAssertNil(draft.assigneeId)
        XCTAssertNil(draft.cashCents)
        XCTAssertNil(draft.alarmMinutes)
        XCTAssertEqual(draft.note, "")
    }

    func testTodayTomorrowAndAnotherDayAreOneTapAway() {
        var form = TaskForm(today: today)
        XCTAssertEqual(form.quickDays.map(form.isOn), [false, false], "without a date none of them is on")
        XCTAssertFalse(form.isOnAnotherDay)
        form.due = form.quickDays[1].date
        XCTAssertEqual(form.quickDays.map(form.isOn), [false, true])
        XCTAssertEqual(form.draft(id: nil, source: nil).dueOn, "2026-11-25")
        form.chooseAnotherDay()
        XCTAssertTrue(form.isOnAnotherDay)
        XCTAssertEqual(form.quickDays.map(form.isOn), [false, false])
        XCTAssertEqual(form.draft(id: nil, source: nil).dueOn, "2026-11-26", "it begins with the day after tomorrow")
    }

    func testChoosingAnotherDayAgainKeepsTheDayThatWasPicked() {
        var form = TaskForm(today: today)
        form.due = FormDates.date(fromISO: "2026-12-18")
        form.chooseAnotherDay()
        XCTAssertEqual(form.draft(id: nil, source: nil).dueOn, "2026-12-18")
    }

    func testATimeCountsOnlyTogetherWithADay() {
        var form = TaskForm(today: today)
        form.hasTime = true
        XCTAssertNil(form.draft(id: nil, source: nil).dueTime, "nine o'clock on no day means nothing")
        form.due = today
        XCTAssertEqual(form.draft(id: nil, source: nil).dueTime, "09:00")
    }

    func testAnAlarmNeedsSomebodyWithAPhoneADayAndATime() {
        var form = TaskForm(today: today)
        form.alarmMinutes = 30
        form.assigneeId = "ALEX"
        form.due = today
        XCTAssertFalse(form.canRing, "no time")
        form.hasTime = true
        XCTAssertTrue(form.canRing)
        XCTAssertEqual(form.draft(id: nil, source: nil).alarmMinutes, 30)
        form.assigneeId = "person:kim"
        XCTAssertFalse(form.canRing, "a child")
        XCTAssertNil(form.draft(id: nil, source: nil).alarmMinutes)
    }

    func testRepeatingBeginsTodayAndOnItsWeekday() {
        var form = TaskForm(today: today)
        form.title = "Müll rausbringen"
        form.repeats = true
        XCTAssertTrue(form.canSave, "nothing more has to be chosen")
        XCTAssertEqual(form.series.startsOn, "2026-11-24")
        XCTAssertEqual(form.series.weekdays, [.tuesday])
        XCTAssertFalse(form.canRing, "a series has no alarm")
        form.rhythm.weekdays = []
        XCTAssertFalse(form.canSave, "every week, but on no day")
    }

    func testRepeatingKeepsTheDayAndTheWeekdaysThatWereChosen() {
        var form = TaskForm(today: today)
        form.title = "Müll rausbringen"
        form.due = FormDates.date(fromISO: "2026-11-27")
        form.repeats = true
        XCTAssertEqual(form.series.startsOn, "2026-11-27")
        XCTAssertEqual(form.series.weekdays, [.friday])
        form.rhythm.weekdays = [.monday]
        form.repeats = false
        form.repeats = true
        XCTAssertEqual(form.series.weekdays, [.monday])
    }

    func testAnExistingTaskComesBackUnchanged() {
        let task = TaskItem(
            id: "t", title: "Formular", assignee: "Alex", assigneeId: "ALEX", dueOn: "2026-12-03", dueTime: "08:30",
            due: "bis 3.12.", status: .open, cashCents: 1250, alarmMinutes: 15, note: "im Ranzen"
        )
        let form = TaskForm(existing: task, today: today)
        XCTAssertTrue(form.isOnAnotherDay)
        let draft = form.draft(id: task.id, source: nil)
        XCTAssertEqual(draft.id, "t")
        XCTAssertEqual(draft.title, "Formular")
        XCTAssertEqual(draft.assigneeId, "ALEX")
        XCTAssertEqual(draft.dueOn, "2026-12-03")
        XCTAssertEqual(draft.dueTime, "08:30")
        XCTAssertEqual(draft.cashCents, 1250)
        XCTAssertEqual(draft.alarmMinutes, 15)
        XCTAssertEqual(draft.note, "im Ranzen")
    }

    func testASuggestionFillsANewTask() {
        let prefill = TaskDraft(id: nil, title: "Elternbrief", assigneeId: nil, dueOn: "2026-11-25", cashCents: 500)
        let form = TaskForm(prefill: prefill, today: today)
        XCTAssertEqual(form.title, "Elternbrief")
        XCTAssertEqual(form.quickDays.map(form.isOn), [false, true])
        XCTAssertEqual(form.draft(id: nil, source: nil).cashCents, 500)
    }
}
