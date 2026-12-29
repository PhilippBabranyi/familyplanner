import XCTest
@testable import FamilyPlanner

/// "A new appointment asks for the title, when and for whom. Everything else can wait."
final class ItemFormTests: XCTestCase {
    /// Tuesday, 24 November 2026.
    private let today = FormDates.date(fromISO: "2026-11-24") ?? Date()

    func testANewAppointmentIsForEveryoneOnTheGivenDay() {
        var form = ItemForm(defaultDate: today)
        XCTAssertFalse(form.canSave, "it needs a name")
        form.title = "Zahnarzt"
        XCTAssertTrue(form.canSave, "nothing else is needed")
        let draft = form.draft(id: nil, source: nil)
        XCTAssertEqual(draft.startsOn, "2026-11-24")
        XCTAssertEqual(draft.time, .at(9, 0))
        XCTAssertNil(draft.assigneeId)
        XCTAssertTrue(draft.weekdays.isEmpty)
        XCTAssertNil(draft.cashCents)
        XCTAssertNil(draft.alarmMinutes)
        XCTAssertEqual(draft.remindMinutes, ReminderChoice.standard)
    }

    func testTodayAndTomorrowAreOneTapAway() {
        var form = ItemForm(defaultDate: today)
        let days = ItemForm.quickDays(today: today)
        XCTAssertEqual(days.map(\.title), ["Heute", "Morgen"])
        XCTAssertEqual(days.map(form.isOn), [true, false])
        form.date = days[1].date
        XCTAssertEqual(days.map(form.isOn), [false, true])
        XCTAssertEqual(form.draft(id: nil, source: nil).startsOn, "2026-11-25")
    }

    func testAnotherDayMarksNeitherOfThem() {
        let form = ItemForm(defaultDate: FormDates.date(fromISO: "2026-11-27") ?? today)
        XCTAssertEqual(ItemForm.quickDays(today: today).map(form.isOn), [false, false])
    }

    func testRepeatingBeginsWithTheWeekdayOfTheChosenDay() {
        var form = ItemForm(defaultDate: today)
        form.title = "Schwimmen"
        form.isSeries = true
        XCTAssertEqual(form.weekdays, [.tuesday])
        XCTAssertTrue(form.canSave)
        form.weekdays = []
        XCTAssertFalse(form.canSave, "a series needs a weekday")
        form.weekdays = [.monday, .friday]
        form.isSeries = false
        form.isSeries = true
        XCTAssertEqual(form.weekdays, [.monday, .friday], "what was chosen stays")
        form.isSeries = false
        XCTAssertTrue(form.draft(id: nil, source: nil).weekdays.isEmpty, "switched off, so it is once only")
    }

    func testAnAlarmOnlyRingsForSomebodyWithAPhone() {
        var form = ItemForm(defaultDate: today)
        form.alarmMinutes = 30
        XCTAssertFalse(form.canRing, "everyone")
        XCTAssertNil(form.draft(id: nil, source: nil).alarmMinutes)
        form.assigneeId = "person:kim"
        XCTAssertFalse(form.canRing, "a child")
        form.assigneeId = "ALEX"
        XCTAssertTrue(form.canRing)
        XCTAssertEqual(form.draft(id: nil, source: nil).alarmMinutes, 30)
    }

    func testAnExistingAppointmentComesBackUnchanged() {
        let item = StoredCalendarItem(
            id: "piano", title: "Klavier", note: "Noten", place: "Musikschule", startsOn: "2026-11-27",
            time: .at(16, 30), weekdays: [.friday], repeatUntil: "2027-03-31", skipHolidays: true, assigneeId: "ALEX",
            cashCents: 1250, alarmMinutes: 15, remindMinutes: 30
        )
        let draft = ItemForm(existing: item, defaultDate: today).draft(id: item.id, source: nil)
        XCTAssertEqual(draft.id, "piano")
        XCTAssertEqual(draft.title, "Klavier")
        XCTAssertEqual(draft.note, "Noten")
        XCTAssertEqual(draft.place, "Musikschule")
        XCTAssertEqual(draft.startsOn, "2026-11-27")
        XCTAssertEqual(draft.time, .at(16, 30))
        XCTAssertEqual(draft.weekdays, [.friday])
        XCTAssertEqual(draft.repeatUntil, "2027-03-31")
        XCTAssertTrue(draft.skipHolidays)
        XCTAssertEqual(draft.assigneeId, "ALEX")
        XCTAssertEqual(draft.cashCents, 1250)
        XCTAssertEqual(draft.alarmMinutes, 15)
        XCTAssertEqual(draft.remindMinutes, 30)
    }

    // MARK: The chips

    func testChipsThatDoNotFitGoOnInTheNextLine() {
        let sizes = [CGSize(width: 60, height: 44), CGSize(width: 100, height: 44), CGSize(width: 90, height: 44)]
        let frames = FlowLayout.frames(for: sizes, width: 200, spacing: 8)
        XCTAssertEqual(frames.map(\.minX), [0, 68, 0])
        XCTAssertEqual(frames.map(\.minY), [0, 0, 52])
        XCTAssertTrue(frames.allSatisfy { $0.maxX <= 200 })
    }

    func testAChipWiderThanTheLineIsMadeNarrower() {
        let frames = FlowLayout.frames(for: [CGSize(width: 500, height: 44)], width: 200, spacing: 8)
        XCTAssertEqual(frames, [CGRect(x: 0, y: 0, width: 200, height: 44)])
    }
}
