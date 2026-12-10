import XCTest
@testable import FamilyPlanner

/// "We are away over Christmas. I enter the trip as an absence; the app asks what happens with the appointments
/// in that time. If the child is away, there is no pickup in those days."
final class AbsenceTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()
    private var weekStart: Date {
        let day = WeekBuilder.date(fromISO: "2026-11-24", calendar: calendar) ?? Date()
        return WeekBuilder.weekStart(containing: day, calendar: calendar)
    }

    private func item(
        _ id: String, on day: String, assignee: String?, weekdays: Set<Weekday> = []
    ) -> StoredCalendarItem {
        StoredCalendarItem(
            id: id, title: id, startsOn: day, time: .at(15, 0), weekdays: weekdays,
            assigneeId: assignee, assignee: assignee
        )
    }

    private func draft(_ first: String, _ last: String, people: Set<String> = []) -> AbsenceDraft {
        AbsenceDraft(label: "Urlaub", startsOn: first, endsOn: last, people: people)
    }

    private var kim: PickupChild { PickupChild(id: "KIM", name: "Kim") }

    // MARK: Which appointments are asked about

    func testOnlyAppointmentsOfThePeopleAwayInThatTimeAreAskedAbout() {
        let data = CalendarData(items: [
            item("alex-in", on: "2026-11-25", assignee: "alex"),
            item("sam-in", on: "2026-11-25", assignee: "sam"),
            item("alex-after", on: "2026-12-05", assignee: "alex"),
            item("nobody-in", on: "2026-11-25", assignee: nil)
        ])
        let trip = draft("2026-11-24", "2026-11-30", people: ["alex"])
        let found = AbsencePlanner.affected(by: trip, in: data, calendar: calendar)
        XCTAssertEqual(found.map(\.itemId), ["alex-in"])
    }

    func testWhenTheWholeFamilyIsAwayEveryAppointmentInThatTimeIsAskedAbout() {
        let data = CalendarData(items: [
            item("alex-in", on: "2026-11-25", assignee: "alex"), item("nobody-in", on: "2026-11-26", assignee: nil),
            item("later", on: "2026-12-20", assignee: "sam")
        ])
        let found = AbsencePlanner.affected(by: draft("2026-11-24", "2026-11-30"), in: data, calendar: calendar)
        XCTAssertEqual(found.map(\.itemId), ["alex-in", "nobody-in"])
    }

    func testEveryDayOfASeriesInTheTimeIsAskedAboutAndMarkedAsSeries() {
        let series = item("ballet", on: "2026-11-02", assignee: "kim", weekdays: [.thursday])
        let trip = draft("2026-11-24", "2026-12-08", people: ["kim"])
        let found = AbsencePlanner.affected(by: trip, in: CalendarData(items: [series]), calendar: calendar)
        XCTAssertEqual(found.map(\.day), ["2026-11-26", "2026-12-03"])
        XCTAssertTrue(found.allSatisfy(\.isSeries))
    }

    func testWhatIsAlreadyCancelledIsNotAskedAboutAgain() {
        let data = CalendarData(items: [item("a", on: "2026-11-25", assignee: "alex")], cancelled: ["a-2026-11-25"])
        let trip = draft("2026-11-24", "2026-11-30")
        XCTAssertTrue(AbsencePlanner.affected(by: trip, in: data, calendar: calendar).isEmpty)
    }

    func testAnAbsenceThatEndsBeforeItStartsFindsNothing() {
        let data = CalendarData(items: [item("a", on: "2026-11-25", assignee: "alex")])
        XCTAssertFalse(draft("2026-11-30", "2026-11-24").isValid)
        let backwards = draft("2026-11-30", "2026-11-24")
        XCTAssertTrue(AbsencePlanner.affected(by: backwards, in: data, calendar: calendar).isEmpty)
    }

    // MARK: Pickup

    private func absence(on day: String, people: Set<String>) -> Absence {
        Absence(id: "x", label: "Urlaub", startsOn: day, endsOn: day, people: people)
    }

    private func pickupData(absence: Absence?) -> CalendarData {
        CalendarData(
            pickups: [.tuesday: .at(15, 0), .wednesday: .at(15, 0)],
            absences: absence.map { [$0] } ?? [], child: kim
        )
    }

    func testThereIsNoPickupOnTheDaysTheChildIsAway() {
        let away = absence(on: "2026-11-25", people: ["person:kim"])
        let plan = WeekBuilder.plan(data: pickupData(absence: away), weekStart: weekStart, calendar: calendar)
        XCTAssertNotNil(plan.pickupTime(on: .tuesday), "the day before the trip the pickup is there")
        XCTAssertNil(plan.pickupTime(on: .wednesday), "no pickup on the day the child is away")
    }

    func testTheAbsenceOfAnotherPersonLeavesThePickupAlone() {
        let away = absence(on: "2026-11-25", people: ["alex"])
        let plan = WeekBuilder.plan(data: pickupData(absence: away), weekStart: weekStart, calendar: calendar)
        XCTAssertNotNil(plan.pickupTime(on: .wednesday))
        XCTAssertEqual(plan.absences[.wednesday]?.count, 1, "but the absence is still noted on the day")
    }

    func testWhenTheWholeFamilyIsAwayThereIsNoPickup() {
        let away = Absence(id: "x", label: "Urlaub", startsOn: "2026-11-24", endsOn: "2026-11-30", people: [])
        let plan = WeekBuilder.plan(data: pickupData(absence: away), weekStart: weekStart, calendar: calendar)
        XCTAssertNil(plan.pickupTime(on: .tuesday))
        XCTAssertNil(plan.pickupTime(on: .wednesday))
    }

    // MARK: Saving with decisions

    @MainActor
    func testSavingAppliesTheDecisionsAndLeavesTheRestAlone() async throws {
        let now = WeekBuilder.date(fromISO: "2026-11-23", calendar: calendar) ?? Date()
        let model = WeekViewModel(source: DemoDataSource(), now: now)
        await model.load()
        let trip = draft("2026-11-23", "2026-11-25", people: ["Alex"])
        let asked = model.affectedAppointments(by: trip)
        XCTAssertEqual(Set(asked.map(\.itemId)), ["mon-tax", "tue-dentist"])
        let decisions = ["mon-tax-2026-11-23": AbsenceDecision.delete, "tue-dentist-2026-11-24": .cancel]
        let saved = await model.saveAbsence(trip, decisions: decisions)
        XCTAssertTrue(saved)
        XCTAssertNil(model.storedItem(id: "mon-tax"), "deleted")
        XCTAssertTrue(model.data.cancelled.contains("tue-dentist-2026-11-24"), "marked as cancelled")
        XCTAssertNotNil(model.storedItem(id: "tue-cake"), "an appointment of somebody else stays")
        XCTAssertEqual(model.data.absences.count, 1)
    }

    @MainActor
    func testAnAppointmentWithoutDecisionStaysAndASeriesIsNeverDeleted() async throws {
        let now = WeekBuilder.date(fromISO: "2026-11-23", calendar: calendar) ?? Date()
        let model = WeekViewModel(source: DemoDataSource(), now: now)
        await model.load()
        let trip = draft("2026-11-23", "2026-11-25", people: ["Alex"])
        let saved = await model.saveAbsence(trip, decisions: [:])
        XCTAssertTrue(saved)
        XCTAssertNotNil(model.storedItem(id: "mon-tax"))
        XCTAssertTrue(model.data.cancelled.isEmpty)
    }

    @MainActor
    func testAnAbsenceCanBeRemovedAgain() async throws {
        let now = WeekBuilder.date(fromISO: "2026-11-23", calendar: calendar) ?? Date()
        let model = WeekViewModel(source: DemoDataSource(), now: now)
        await model.load()
        _ = await model.saveAbsence(draft("2026-12-20", "2026-12-30"), decisions: [:])
        let id = try XCTUnwrap(model.data.absences.first?.id)
        let removed = await model.deleteAbsence(id: id)
        XCTAssertTrue(removed)
        XCTAssertTrue(model.data.absences.isEmpty)
    }
}
