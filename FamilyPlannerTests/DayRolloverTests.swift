import XCTest
@testable import FamilyPlanner

/// "The app stayed open overnight and still showed Friday." Today moves on by itself, at the latest when the app
/// loads again after coming back to the front.
@MainActor
final class DayRolloverTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()

    private func date(_ day: Int, hour: Int = 10) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    func testOnTheNextMorningTodayIsTheNextDay() async {
        var now = date(4)
        let model = WeekViewModel(source: DemoDataSource(), now: now, clock: { now })
        XCTAssertEqual(model.todayWeekday, .friday)
        now = date(5, hour: 8)
        await model.load()
        XCTAssertEqual(model.todayWeekday, .saturday)
        XCTAssertEqual(model.dayNumber(.saturday), 5)
    }

    func testOnMondayTheCurrentWeekIsTheNewWeekAndIsShown() async {
        var now = date(6)
        let model = WeekViewModel(source: DemoDataSource(), now: now, clock: { now })
        let oldWeek = model.weekStart
        now = date(7, hour: 7)
        await model.load()
        XCTAssertNotEqual(model.weekStart, oldWeek)
        XCTAssertEqual(model.todayWeekday, .monday)
        XCTAssertTrue(model.isShowingCurrentWeek)
        XCTAssertEqual(model.shownWeekStart, model.weekStart)
    }

    func testSomeoneLookingAtAnotherWeekStaysThere() async {
        var now = date(6)
        let model = WeekViewModel(source: DemoDataSource(), now: now, clock: { now })
        model.showWeek(offsetBy: 2)
        let shown = model.shownWeekStart
        now = date(7, hour: 7)
        await model.load()
        XCTAssertEqual(model.shownWeekStart, shown)
        XCTAssertFalse(model.isShowingCurrentWeek)
    }

    func testWithoutAClockTodayStaysAsGiven() async {
        let model = WeekViewModel(source: DemoDataSource(), now: date(4))
        await model.load()
        XCTAssertEqual(model.todayWeekday, .friday)
    }
}
