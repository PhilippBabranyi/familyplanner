import XCTest
@testable import FamilyPlanner

/// "Appointments that are over are shown greyed out."
final class PastItemTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()
    /// Wednesday 23 December 2026, 10:27.
    private var now: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 10, minute: 27))! }

    private func appointment(at hour: Int, _ minute: Int = 0) -> WeekItem {
        WeekItem(id: "a", time: .at(hour, minute), title: "Termin")
    }

    func testAnAppointmentEarlierTodayIsOver() {
        XCTAssertTrue(appointment(at: 9, 0).isPast(on: "2026-12-23", now: now, calendar: calendar))
        XCTAssertTrue(appointment(at: 10, 26).isPast(on: "2026-12-23", now: now, calendar: calendar))
    }

    func testAnAppointmentNowOrLaterTodayIsNot() {
        XCTAssertFalse(appointment(at: 10, 27).isPast(on: "2026-12-23", now: now, calendar: calendar))
        XCTAssertFalse(appointment(at: 14, 0).isPast(on: "2026-12-23", now: now, calendar: calendar))
    }

    func testEarlierDaysAreOverWholeAndLaterDaysNot() {
        XCTAssertTrue(appointment(at: 23, 59).isPast(on: "2026-12-22", now: now, calendar: calendar))
        XCTAssertTrue(appointment(at: 8, 0).isPast(on: "2026-11-30", now: now, calendar: calendar))
        XCTAssertFalse(appointment(at: 0, 0).isPast(on: "2026-12-24", now: now, calendar: calendar))
        XCTAssertFalse(appointment(at: 0, 0).isPast(on: "2027-01-02", now: now, calendar: calendar))
    }

    func testTasksAreNeverGreyedOut() {
        var task = appointment(at: 9, 0)
        task.taskId = "t-1"
        XCTAssertFalse(task.isPast(on: "2026-12-22", now: now, calendar: calendar))
    }
}
