import XCTest
@testable import FamilyPlanner

/// "Above each day stands its date as day and month with two digits each, today 01.01."
final class DayHeadingTests: XCTestCase {
    func testTheDateHasTwoDigitsForDayAndMonth() {
        XCTAssertEqual(DayHeading.date("2027-01-01"), "01.01.")
        XCTAssertEqual(DayHeading.date("2026-12-31"), "31.12.")
        XCTAssertEqual(DayHeading.date("2027-03-09"), "09.03.")
    }
}
