import XCTest
@testable import FamilyPlanner

/// "For each appointment I choose how long before it the push comes (none, 15, 30 minutes, 1, 2 hours, 1 day)."
final class EventReminderTimeTests: XCTestCase {
    private func json(_ value: some Encodable) throws -> [String: Any] {
        let data = try JSONEncoder().encode(value)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func draft(remind: Int? = nil, id: String? = nil) -> CalendarItemDraft {
        var draft = CalendarItemDraft(
            id: id, title: "Erinnerungstermin", note: "", startsOn: "2026-12-03", time: .at(15, 30), weekdays: [],
            repeatUntil: nil, skipHolidays: false, assigneeId: nil, cashCents: nil
        )
        if let remind { draft.remindMinutes = remind }
        return draft
    }

    private func row(remind: String?) throws -> CalendarItemRow {
        let part = remind.map { ",\"remind_minutes\":\($0)" } ?? ""
        let text = """
        {"id":"00000000-0000-0000-0000-000000000001","title":"Zahnarzt","note":null,"starts_on":"2026-12-03",
        "at_time":"15:30:00","weekdays":[],"repeat_until":null,"skip_holidays":false,"assignee":null,
        "assignee_person":null,"cash_cents":null,"alarm_minutes":null\(part)}
        """
        return try JSONDecoder().decode(CalendarItemRow.self, from: Data(text.utf8))
    }

    // MARK: The choices

    func testTheChoicesAreExactlyTheOnesTheDatabaseAccepts() {
        XCTAssertEqual(ReminderChoice.all, [-1, 15, 30, 60, 120, 1440])
    }

    func testTheStandardIsOneHourLikeBefore() {
        XCTAssertEqual(ReminderChoice.standard, 60)
        XCTAssertEqual(draft().remindMinutes, 60)
        let stored = StoredCalendarItem(id: "a", title: "T", startsOn: "2026-12-03", time: .at(9, 0))
        XCTAssertEqual(stored.remindMinutes, 60)
    }

    func testEveryChoiceHasAGermanName() {
        XCTAssertEqual(ReminderChoice.all.map(ReminderChoice.title), [
            "Keine", "15 Minuten vorher", "30 Minuten vorher", "1 Stunde vorher", "2 Stunden vorher", "1 Tag vorher"
        ])
    }

    func testUnknownOrMissingValuesCountAsTheStandard() {
        XCTAssertEqual(ReminderChoice.clean(nil), 60)
        XCTAssertEqual(ReminderChoice.clean(45), 60)
        XCTAssertEqual(ReminderChoice.clean(0), 60)
        XCTAssertEqual(ReminderChoice.clean(-1), -1, "none stays none")
        XCTAssertEqual(ReminderChoice.clean(1440), 1440)
    }

    // MARK: Saving and loading

    func testTheChoiceIsRememberedAfterSaving() async throws {
        let source = DemoDataSource()
        try await source.saveCalendarItem(draft(remind: 1440))
        let items = try await source.loadCalendar().flatMap(\.items)
        XCTAssertEqual(items.first { $0.title == "Erinnerungstermin" }?.remindMinutes, 1440)
    }

    func testNoReminderIsRemembered() async throws {
        let source = DemoDataSource()
        try await source.saveCalendarItem(draft(remind: ReminderChoice.none))
        let items = try await source.loadCalendar().flatMap(\.items)
        XCTAssertEqual(items.first { $0.title == "Erinnerungstermin" }?.remindMinutes, -1)
    }

    func testTheChoiceCanBeChangedLater() async throws {
        let source = DemoDataSource()
        try await source.saveCalendarItem(draft(remind: 15, id: "dentist"))
        try await source.saveCalendarItem(draft(remind: 120, id: "dentist"))
        let items = try await source.loadCalendar().flatMap(\.items)
        XCTAssertEqual(items.first { $0.id == "dentist" }?.remindMinutes, 120)
    }

    func testAnAppointmentPutBackAfterDeletingKeepsItsChoice() {
        var stored = StoredCalendarItem(id: "a", title: "T", startsOn: "2026-12-03", time: .at(9, 0))
        stored.remindMinutes = 30
        XCTAssertEqual(stored.restoreDraft.remindMinutes, 30)
    }

    // MARK: Database

    func testTheChoiceIsSentToTheDatabase() throws {
        let body = try json(CalendarItemWrite(familyId: UUID(), draft: draft(remind: 120)))
        XCTAssertEqual(body["remind_minutes"] as? Int, 120)
        let none = try json(CalendarItemWrite(familyId: UUID(), draft: draft(remind: -1)))
        XCTAssertEqual(none["remind_minutes"] as? Int, -1)
    }

    func testAValueTheDatabaseWouldRefuseIsNotSent() throws {
        let body = try json(CalendarItemWrite(familyId: UUID(), draft: draft(remind: 45)))
        XCTAssertEqual(body["remind_minutes"] as? Int, 60)
    }

    func testARowBecomesAnAppointmentWithItsChoice() throws {
        XCTAssertEqual(try row(remind: "1440").makeItem(names: PeopleNames())?.remindMinutes, 1440)
        XCTAssertEqual(try row(remind: "-1").makeItem(names: PeopleNames())?.remindMinutes, -1)
    }

    func testARowWithoutTheColumnOrWithNullCountsAsOneHour() throws {
        XCTAssertEqual(try row(remind: nil).makeItem(names: PeopleNames())?.remindMinutes, 60)
        XCTAssertEqual(try row(remind: "null").makeItem(names: PeopleNames())?.remindMinutes, 60)
    }

    // MARK: Backup

    func testTheBackupKeepsTheChoice() async throws {
        let source = DemoDataSource()
        try await source.saveCalendarItem(draft(remind: 30))
        let data = try await FamilyBackup.make(from: source, now: Date())
        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let entries = file["calendar"] as? [[String: Any]] ?? []
        let entry = try XCTUnwrap(entries.first { $0["title"] as? String == "Erinnerungstermin" })
        XCTAssertEqual(entry["remindMinutes"] as? Int, 30)
    }
}
