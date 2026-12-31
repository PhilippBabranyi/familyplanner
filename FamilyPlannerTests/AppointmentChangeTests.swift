import XCTest
@testable import FamilyPlanner

/// "The ballet school writes that Tuesday is off. The bell offers to cancel the lesson that is already there, one
/// tap does it, and no second entry appears. A new time moves the appointment instead."
@MainActor
final class AppointmentChangeTests: XCTestCase {
    private let today = WeekBuilder.date(fromISO: "2026-11-23", calendar: WeekBuilder.calendar()) ?? Date()

    private func setUp(weekdays: Set<Weekday>) async throws -> (DemoDataSource, WeekViewModel) {
        let source = DemoDataSource()
        try await source.saveCalendarItem(CalendarItemDraft(
            id: "ABC-BALLET", title: "Ballett", note: "Schläppchen", startsOn: "2026-11-24", time: .at(16, 0),
            weekdays: weekdays, repeatUntil: nil, skipHolidays: false, assigneeId: nil, cashCents: nil
        ))
        return (source, WeekViewModel(source: source, now: today))
    }

    private func suggestion(
        _ kind: InboxSuggestion.Kind, date: String = "2026-11-24", time: TimeOfDay = .at(16, 0),
        itemId: String = "abc-ballet", series: Bool = true
    ) -> InboxSuggestion {
        InboxSuggestion(
            id: "s1", kind: kind, title: "Ballett", date: date, time: time, summary: "", sender: "Foto",
            subject: "Foto",
            target: .init(itemId: itemId, onDate: "2026-11-24", title: "Ballett", time: "16:00", series: series)
        )
    }

    private func ballet(_ model: WeekViewModel, on day: Weekday) -> [WeekItem] {
        model.plan.items(on: day).filter { $0.title == "Ballett" }
    }

    func testACancellationMarksTheExistingAppointment() async throws {
        let (_, model) = try await setUp(weekdays: [.tuesday])
        let failure = await model.apply(suggestion(.cancel))
        XCTAssertNil(failure)
        XCTAssertEqual(ballet(model, on: .tuesday).map(\.cancelled), [true])
    }

    func testASingleAppointmentIsMovedNotCopied() async throws {
        let (_, model) = try await setUp(weekdays: [])
        let failure = await model.apply(suggestion(.move, date: "2026-11-27", time: .at(17, 30), series: false))
        XCTAssertNil(failure)
        XCTAssertTrue(ballet(model, on: .tuesday).isEmpty)
        XCTAssertEqual(ballet(model, on: .friday).map(\.time), [.at(17, 30)])
        XCTAssertEqual(ballet(model, on: .friday).map(\.note), ["Schläppchen"])
    }

    func testOfASeriesOnlyTheOneDayMovesEvenWhenConfirmedTwice() async throws {
        let (_, model) = try await setUp(weekdays: [.tuesday, .thursday])
        let moved = suggestion(.move, date: "2026-11-27")
        _ = await model.apply(moved)
        _ = await model.apply(moved)
        XCTAssertEqual(ballet(model, on: .tuesday).map(\.cancelled), [true])
        XCTAssertEqual(ballet(model, on: .friday).count, 1)
        XCTAssertEqual(ballet(model, on: .thursday).map(\.cancelled), [false])
    }

    func testAnAppointmentThatWasDeletedSaysSoAndAddsNothing() async throws {
        let (_, model) = try await setUp(weekdays: [])
        let failure = await model.apply(suggestion(.move, date: "2026-11-27", itemId: "gone"))
        XCTAssertEqual(failure, "Den Termin „Ballett“ gibt es nicht mehr.")
        XCTAssertTrue(ballet(model, on: .friday).isEmpty)
    }

    func testTheCardNamesOldAndNewTime() {
        let moved = suggestion(.move, date: "2026-11-27", time: .at(17, 30))
        XCTAssertEqual(moved.facts, [
            "Bisher \(DueText.short("2026-11-24")) um 16:00", "Neu \(DueText.short("2026-11-27")) um 17:30",
        ])
        XCTAssertEqual(moved.kind.acceptTitle, "Verschieben")
        XCTAssertEqual(suggestion(.cancel).kind.acceptTitle, "Fällt aus")
    }

    func testAChangeFromTheServerNeedsItsAppointment() throws {
        let json = #"{"kind":"cancel","title":"Ballett","date":"2026-11-24","time":"16:00","summary":"Fällt aus.","#
            + #""target":{"itemId":"abc","onDate":"2026-11-24","title":"Ballett","time":"16:00","series":true}}"#
        let payload = try JSONDecoder().decode(SuggestionPayload.self, from: Data(json.utf8))
        let read = InboxSuggestion(id: "1", payload: payload, sender: "s", subject: "b", link: "")
        XCTAssertEqual(read?.kind, .cancel)
        XCTAssertEqual(read?.target?.onDate, "2026-11-24")

        var without = payload
        without.target = nil
        XCTAssertNil(InboxSuggestion(id: "1", payload: without, sender: "s", subject: "b", link: ""))
    }
}
