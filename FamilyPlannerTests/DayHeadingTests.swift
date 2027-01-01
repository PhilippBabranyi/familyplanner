import XCTest
@testable import FamilyPlanner

/// "Above each day stands its date as day and month with two digits each, today 01.01."
final class DayHeadingTests: XCTestCase {
    func testTheDateHasTwoDigitsForDayAndMonth() {
        XCTAssertEqual(DayHeading.date("2027-01-01"), "01.01.")
        XCTAssertEqual(DayHeading.date("2026-12-31"), "31.12.")
        XCTAssertEqual(DayHeading.date("2027-03-09"), "09.03.")
    }

    /// "Today stands out, past days fade, later days look normal." Also across the turn of the year.
    func testOnlyDaysBeforeTodayFade() {
        let today = "2027-01-01"
        XCTAssertEqual(DayTense(day: "2026-12-31", today: today), .past)
        XCTAssertEqual(DayTense(day: today, today: today), .today)
        XCTAssertEqual(DayTense(day: "2027-01-02", today: today), .ahead)
        XCTAssertEqual([DayTense.past, .today, .ahead].map(\.isFaded), [true, false, false])
    }

    /// "The weather in colour only for today, lighter for the days to come."
    func testOnlyTodaysWeatherIsInColour() {
        XCTAssertEqual([DayTense.past, .today, .ahead].map(\.hasColourfulWeather), [false, true, false])
    }
}
