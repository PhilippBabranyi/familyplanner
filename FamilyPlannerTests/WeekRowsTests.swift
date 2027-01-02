import XCTest
@testable import FamilyPlanner

/// The rows of the week page, the strip of days above them, and which day is marked while scrolling.
final class WeekRowsTests: XCTestCase {
    private func item(_ id: String, _ hour: Int, cash: Int? = nil) -> WeekItem {
        WeekItem(id: id, time: .at(hour, 0), title: id, tag: cash.map { .cash(cents: $0) }, sourceId: id)
    }

    private func plan(_ items: [Weekday: [WeekItem]] = [:]) -> WeekPlan {
        WeekPlan(
            pickup: PickupSchedule(pickupDays: [], defaultTime: .at(15, 0), exceptions: [:]), itemsByDay: items
        )
    }

    private func content(_ items: [Weekday: [WeekItem]], start: Weekday = .monday) -> WeekContent {
        WeekContent(entries: items.mapValues { $0.map { DayEntry($0) } }, plan: plan(items), startDay: start)
    }

    // MARK: Rows

    func testEveryDayHasItsHeadingAlsoAnEmptyOne() {
        let rows = content([.tuesday: [item("a", 9)]]).rows
        XCTAssertEqual(rows.filter { $0.content == .heading }.map(\.day), Weekday.allCases)
        XCTAssertEqual(rows.filter { $0.content == .empty }.count, 6)
        XCTAssertEqual(Set(rows.map(\.id)).count, rows.count, "scrolling to a day needs ids that are there once")
    }

    func testTheEntriesOfADayLookLikeOneCard() {
        let rows = content([.tuesday: [item("a", 9), item("b", 10), item("c", 11)]]).rows
        let card = rows.filter { $0.day == .tuesday && $0.content != .heading }
        XCTAssertEqual(card.map(\.isFirst), [true, false, false])
        XCTAssertEqual(card.map(\.isLast), [false, false, true])
    }

    func testHolidayAbsenceAndBirthdayComeBeforeTheEntries() {
        var plan = plan([.tuesday: [item("a", 9)]])
        plan.holidays = [.tuesday: "Herbstferien"]
        plan.absences = [.tuesday: [Absence(id: "x", label: "Reise", startsOn: "", endsOn: "", people: [])]]
        var content = WeekContent(entries: [.tuesday: [DayEntry(item("a", 9))]], plan: plan)
        content.occasions = [.tuesday: [
            Occasion(id: "o", name: "Oma Test", kind: .birthday, month: 11, day: 24, remindDays: 0)
        ]]
        let ids = content.rows.filter { $0.day == .tuesday }.map(\.id)
        XCTAssertEqual(ids, ["day-2", "holiday-2", "absence-x-2", "occasion-o-2", "a"])
    }

    func testTheCashOfTheWeekStandsRightAboveTheDayThePageBeginsWith() {
        let items: [Weekday: [WeekItem]] = [.friday: [item("sitter", 19, cash: 2000)]]
        let week = content(items, start: .wednesday)
        let index = week.rows.firstIndex { $0.content == .cash }
        XCTAssertEqual(index.map { week.rows[$0 + 1].id }, WeekContent.headingId(.wednesday))
        XCTAssertEqual(week.target(.wednesday), WeekContent.cashId, "so it is seen without scrolling")
        XCTAssertEqual(week.target(.friday), WeekContent.headingId(.friday))
        XCTAssertFalse(content([:]).rows.contains { $0.content == .cash })
        XCTAssertEqual(content([:]).target(.monday), WeekContent.headingId(.monday))
    }

    // MARK: The strip

    func testADayWithoutAPersonHasAQuestionMark() {
        let way = DayWay(direction: .pickup, day: "2026-11-24", child: PickupChild(id: "KIM", name: "Kim"))
        var pickup = DayEntry(id: "p", kind: .way(way), time: .at(15, 20), title: way.title, isOpen: true)
        var week = WeekContent(entries: [.tuesday: [DayEntry(item("a", 9)), pickup]], plan: plan())
        func tuesday() -> DayMark { week.marks(today: .tuesday) { 22 + $0.rawValue }[1] }
        XCTAssertEqual(tuesday().question, "Wer holt ab?")
        XCTAssertEqual(tuesday().spokenText, "Dienstag, 24., 2 Einträge, Wer holt ab?")
        XCTAssertTrue(tuesday().isToday)
        pickup.isOpen = false
        week.entries[.tuesday] = [pickup]
        XCTAssertNil(tuesday().question)
        XCTAssertEqual(tuesday().spokenText, "Dienstag, 24., 1 Eintrag")
        pickup.isCancelled = true
        week.entries[.tuesday] = [pickup]
        XCTAssertEqual(tuesday().count, 0, "what does not take place is not counted")
        XCTAssertEqual(tuesday().spokenText, "Dienstag, 24., Nichts eingetragen")
    }

    // MARK: The marked day follows the finger

    func testTheDayAtTheTopIsTheLastOneWhoseHeadingReachedIt() {
        var place = WeekPlace()
        XCTAssertNil(place.day)
        place.heading(of: .tuesday, isAt: 10)
        place.heading(of: .wednesday, isAt: 320)
        XCTAssertEqual(place.day, .tuesday)
        place.heading(of: .tuesday, isAt: -260)
        place.heading(of: .wednesday, isAt: 50)
        XCTAssertEqual(place.day, .wednesday)
    }

    func testBetweenTwoHeadingsItIsTheDayBefore() {
        var place = WeekPlace()
        place.heading(of: .tuesday, isAt: 0)
        place.heading(of: .wednesday, isAt: 400)
        place.headingLeft(.tuesday)
        XCTAssertEqual(place.day, .tuesday, "its entries are still at the top")
        place.headingLeft(.wednesday)
        XCTAssertNil(place.day, "no heading in sight: nothing changes")
    }

    // The list cannot be scrolled far enough to bring the last headings to the top. Without a rule for the end of the
    // list, Saturday and Sunday could never be marked by scrolling, and a scroll from a tapped Saturday jumped back.
    func testAtTheEndOfTheListTheDayThatIsMarkedStaysWhileItsHeadingIsOnTheScreen() {
        var place = WeekPlace()
        place.heading(of: .thursday, isAt: -300)
        place.heading(of: .friday, isAt: 10)
        place.heading(of: .saturday, isAt: 180)
        place.heading(of: .sunday, isAt: 330)
        place.listEnd(isVisible: true)
        XCTAssertEqual(place.day(keeping: .saturday), .saturday, "a scroll by one finger width must not change it")
        XCTAssertEqual(place.day(keeping: .sunday), .sunday)
        XCTAssertEqual(place.day(keeping: nil), .sunday, "nothing marked yet: the last day in sight")
    }

    func testAtTheEndTheLastDayInSightIsMarkedIfTheMarkedOneIsGone() {
        var place = WeekPlace()
        place.heading(of: .saturday, isAt: 120)
        place.heading(of: .sunday, isAt: 300)
        place.listEnd(isVisible: true)
        XCTAssertEqual(place.day(keeping: .wednesday), .sunday)
    }

    func testBeforeTheEndTheTopDayDecidesAsBefore() {
        var place = WeekPlace()
        place.heading(of: .thursday, isAt: 10)
        place.heading(of: .friday, isAt: 320)
        place.listEnd(isVisible: false)
        XCTAssertEqual(place.day(keeping: .saturday), .thursday)
        place.listEnd(isVisible: true)
        place.listEnd(isVisible: false)
        XCTAssertEqual(place.day(keeping: .friday), .thursday, "leaving the end gives the decision back to the top")
    }

    // MARK: Which week

    func testTheRangeNamesBothMonthsAndAnotherYear() throws {
        func text(_ start: String, today: String = "2026-11-24") throws -> String {
            let calendar = WeekBuilder.calendar()
            return WeekRange.text(
                from: try XCTUnwrap(WeekBuilder.date(fromISO: start, calendar: calendar)),
                today: try XCTUnwrap(WeekBuilder.date(fromISO: today, calendar: calendar))
            )
        }
        XCTAssertEqual(try text("2026-11-23"), "23.–29. November")
        XCTAssertEqual(try text("2026-11-30"), "30. November–6. Dezember")
        XCTAssertEqual(try text("2026-12-28"), "28. Dezember–3. Januar")
        XCTAssertEqual(try text("2027-01-04"), "4.–10. Januar 2027")
    }
}
