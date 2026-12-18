import XCTest
@testable import FamilyPlanner

/// "On Monday the watch still showed Friday. Now it shows today's day from the week, says how old it is, and asks
/// to open the app when the week does not reach any more."
final class WatchStaleTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()

    private func moment(_ day: String, _ hour: Int = 8) -> Date {
        let start = WeekBuilder.date(fromISO: day, calendar: calendar) ?? Date()
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: start) ?? start
    }

    private func snapshot(_ title: String, made: Date, days: [TodaySnapshot]? = nil) -> TodaySnapshot {
        TodaySnapshot(dayTitle: title, madeAt: made, holiday: nil, pickup: nil, entries: [], cash: nil, days: days)
    }

    private var week: TodaySnapshot {
        let made = moment("2026-12-11")
        let days = ["Samstag", "Sonntag", "Montag", "Dienstag"].map { snapshot($0, made: made) }
        return snapshot("Freitag", made: made, days: days)
    }

    func testOnTheDayItWasMadeTheSnapshotItselfIsShown() throws {
        let shown = try XCTUnwrap(week.dayForToday(now: moment("2026-12-11", 20), calendar: calendar))
        XCTAssertEqual(shown.day.dayTitle, "Freitag")
        XCTAssertEqual(shown.offset, 0)
    }

    func testOnMondayTheMondayOfTheWeekIsShownNotFriday() throws {
        let shown = try XCTUnwrap(week.dayForToday(now: moment("2026-12-14"), calendar: calendar))
        XCTAssertEqual(shown.day.dayTitle, "Montag")
        XCTAssertEqual(shown.offset, 3)
    }

    func testWhenTheWeekDoesNotReachNothingIsShown() {
        XCTAssertNil(week.dayForToday(now: moment("2026-12-16"), calendar: calendar), "5 days later, 4 are in the week")
        XCTAssertNil(week.dayForToday(now: moment("2026-12-30"), calendar: calendar))
    }

    func testASnapshotWithoutAWeekIsOnlyGoodForItsOwnDay() {
        let lonely = snapshot("Freitag", made: moment("2026-12-11"))
        XCTAssertNotNil(lonely.dayForToday(now: moment("2026-12-11", 23), calendar: calendar))
        XCTAssertNil(lonely.dayForToday(now: moment("2026-12-12"), calendar: calendar))
    }

    func testASnapshotFromTheFutureIsNotShown() {
        XCTAssertNil(week.dayForToday(now: moment("2026-12-10"), calendar: calendar))
    }

    func testTheHintAppearsAfterSixHoursAndNamesTimeOrDay() {
        let made = moment("2026-12-11", 8)
        XCTAssertFalse(StaleHint.isNeeded(madeAt: made, now: made.addingTimeInterval(5 * 3600)))
        XCTAssertTrue(StaleHint.isNeeded(madeAt: made, now: made.addingTimeInterval(7 * 3600)))
        XCTAssertEqual(
            StaleHint.text(madeAt: made, now: moment("2026-12-11", 16), calendar: calendar),
            "Stand von 08:00 Uhr. Öffne die App auf dem iPhone."
        )
        XCTAssertTrue(StaleHint.text(madeAt: made, now: moment("2026-12-14"), calendar: calendar).contains("Fr"))
    }
}
