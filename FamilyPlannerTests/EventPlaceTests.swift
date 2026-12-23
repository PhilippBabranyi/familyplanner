import XCTest
@testable import FamilyPlanner

/// "An appointment can have a place ('Schwimmbad Essen'). The place shows in the week, and the weather is
/// asked for that place."
final class EventPlaceTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()

    private func json(_ value: some Encodable) throws -> [String: Any] {
        let data = try JSONEncoder().encode(value)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func draft(place: String, id: String? = nil) -> CalendarItemDraft {
        CalendarItemDraft(
            id: id, title: "Ortstermin", note: "", startsOn: "2026-12-03", time: .at(15, 30), weekdays: [],
            repeatUntil: nil, skipHolidays: false, assigneeId: nil, cashCents: nil, place: place
        )
    }

    private func weekItem(place: String?) throws -> WeekItem {
        let stored = StoredCalendarItem(
            id: "a", title: "Schwimmen", place: place, startsOn: "2026-12-03", time: .at(15, 30)
        )
        let start = try XCTUnwrap(WeekBuilder.date(fromISO: "2026-11-30", calendar: calendar))
        let plan = WeekBuilder.plan(data: CalendarData(items: [stored]), weekStart: start, calendar: calendar)
        return try XCTUnwrap(plan.items(on: .thursday).first)
    }

    // MARK: Cleaning

    func testAPlaceLosesBlanksAtTheEnds() {
        XCTAssertEqual(CalendarItemDraft.cleanedPlace("  Schwimmbad Essen \n"), "Schwimmbad Essen")
    }

    func testAPlaceIsCutAtTheLengthTheDatabaseAccepts() {
        let long = String(repeating: "x", count: 150)
        XCTAssertEqual(CalendarItemDraft.cleanedPlace(long).count, CalendarItemDraft.placeLimit)
        XCTAssertEqual(CalendarItemDraft.placeLimit, 100)
    }

    // MARK: Week

    func testThePlaceShowsInTheWeek() throws {
        XCTAssertEqual(try weekItem(place: "Schwimmbad Essen").place, "Schwimmbad Essen")
    }

    func testAnAppointmentWithoutAPlaceHasNone() throws {
        XCTAssertNil(try weekItem(place: nil).place)
    }

    // MARK: Saving

    func testTheSavedAppointmentKeepsItsPlace() async throws {
        let source = DemoDataSource()
        try await source.saveCalendarItem(draft(place: "  Schwimmbad Essen "))
        let items = try await source.loadCalendar().flatMap(\.items)
        XCTAssertEqual(items.first { $0.title == "Ortstermin" }?.place, "Schwimmbad Essen")
    }

    func testABlankPlaceMeansNoPlace() async throws {
        let source = DemoDataSource()
        try await source.saveCalendarItem(draft(place: "   "))
        let items = try await source.loadCalendar().flatMap(\.items)
        let saved = try XCTUnwrap(items.first { $0.title == "Ortstermin" }, "the appointment was saved")
        XCTAssertNil(saved.place)
    }

    func testThePlaceCanBeChangedAndRemovedLater() async throws {
        let source = DemoDataSource()
        try await source.saveCalendarItem(draft(place: "Schwimmbad Essen", id: "swim"))
        try await source.saveCalendarItem(draft(place: "Schule", id: "swim"))
        var items = try await source.loadCalendar().flatMap(\.items)
        XCTAssertEqual(items.first { $0.id == "swim" }?.place, "Schule")
        try await source.saveCalendarItem(draft(place: "", id: "swim"))
        items = try await source.loadCalendar().flatMap(\.items)
        let removed = try XCTUnwrap(items.first { $0.id == "swim" }, "the appointment is still there")
        XCTAssertNil(removed.place)
    }

    func testAnAppointmentPutBackAfterDeletingKeepsItsPlace() {
        let stored = StoredCalendarItem(
            id: "a", title: "Schwimmen", place: "Schwimmbad Essen", startsOn: "2026-12-03", time: .at(15, 30)
        )
        XCTAssertEqual(stored.restoreDraft.place, "Schwimmbad Essen")
    }

    // MARK: Database

    func testThePlaceIsSentToTheDatabaseWithoutBlanks() throws {
        let body = try json(CalendarItemWrite(familyId: UUID(), draft: draft(place: "  Schule ")))
        XCTAssertEqual(body["place"] as? String, "Schule")
    }

    func testAnEmptyPlaceIsSentAsEmptyTextSoItClearsTheOldOne() throws {
        let body = try json(CalendarItemWrite(familyId: nil, draft: draft(place: "", id: "swim")))
        XCTAssertEqual(body["place"] as? String, "")
    }

    func testARowWithAPlaceBecomesAnAppointmentWithThatPlace() throws {
        let row = try row(place: "\"Schwimmbad Essen\"")
        XCTAssertEqual(row.makeItem(names: PeopleNames())?.place, "Schwimmbad Essen")
    }

    func testARowWithAnEmptyPlaceHasNoPlace() throws {
        let row = try row(place: "\"\"")
        XCTAssertNil(row.makeItem(names: PeopleNames())?.place)
    }

    func testARowWithoutAPlaceColumnStillLoads() throws {
        let row = try row(place: nil)
        XCTAssertNil(row.makeItem(names: PeopleNames())?.place)
    }

    private func row(place: String?) throws -> CalendarItemRow {
        let placePart = place.map { ",\"place\":\($0)" } ?? ""
        let text = """
        {"id":"00000000-0000-0000-0000-000000000001","title":"Schwimmen","note":null,"starts_on":"2026-12-03",
        "at_time":"15:30:00","weekdays":[],"repeat_until":null,"skip_holidays":false,"assignee":null,
        "assignee_person":null,"cash_cents":null,"alarm_minutes":null\(placePart)}
        """
        return try JSONDecoder().decode(CalendarItemRow.self, from: Data(text.utf8))
    }

    // MARK: Backup

    func testTheBackupKeepsThePlace() async throws {
        let source = DemoDataSource()
        try await source.saveCalendarItem(draft(place: "Schwimmbad Essen"))
        let data = try await FamilyBackup.make(from: source, now: Date())
        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let entries = file["calendar"] as? [[String: Any]] ?? []
        let entry = try XCTUnwrap(entries.first { $0["title"] as? String == "Ortstermin" })
        XCTAssertEqual(entry["place"] as? String, "Schwimmbad Essen")
    }
}
