import XCTest
@testable import FamilyPlanner

/// "On the watch face I see what is next today, and when a pickup is still open."
final class ComplicationContentTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()
    private let today = "2026-12-18"

    private func moment(_ hour: Int, _ minute: Int = 0) -> Date {
        let start = WeekBuilder.date(fromISO: today, calendar: calendar) ?? Date()
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: start) ?? start
    }

    private func entry(_ id: String, _ time: String?, title: String? = nil, task: Bool = false) -> TodaySnapshot.Entry {
        TodaySnapshot.Entry(
            id: id, time: time, title: title ?? "T-\(id)", who: nil, isTask: task, isDone: false
        )
    }

    private func content(
        _ entries: [TodaySnapshot.Entry], pickupOpen: Bool? = nil, holiday: String? = nil, now: Date? = nil
    ) -> WidgetContent {
        let snapshot = TodaySnapshot(
            dayTitle: "Freitag", madeAt: moment(7), holiday: holiday, pickup: pickupOpen == nil ? nil : "15:20",
            entries: entries, cash: nil, pickupOpen: pickupOpen, days: nil
        )
        return WidgetContent.make(snapshot: snapshot, now: now ?? moment(8), limit: 8, calendar: calendar)
    }

    func testTheNextAppointmentsAreShownWithTheirTime() {
        let lines = content([entry("a", "09:00", title: "Zahnarzt"), entry("b", "11:30", title: "Chor")])
            .complicationLines(limit: 3)
        XCTAssertEqual(lines, ["09:00 Zahnarzt", "11:30 Chor"])
    }

    func testAnOpenPickupComesFirst() {
        let lines = content([entry("a", "09:00", title: "Zahnarzt")], pickupOpen: true).complicationLines(limit: 3)
        XCTAssertEqual(lines, ["🚗 Abholung offen", "09:00 Zahnarzt"])
    }

    func testAPickupThatIsTakenCareOfIsNotMentioned() {
        let lines = content([entry("a", "09:00", title: "Zahnarzt")], pickupOpen: false).complicationLines(limit: 3)
        XCTAssertEqual(lines, ["09:00 Zahnarzt"])
    }

    func testNeverMoreLinesThanThereIsRoomFor() {
        let many = (0..<6).map { entry("e\($0)", "1\($0):00", title: "E\($0)") }
        XCTAssertEqual(content(many).complicationLines(limit: 3).count, 3)
        XCTAssertEqual(content(many, pickupOpen: true).complicationLines(limit: 3).count, 3)
        XCTAssertEqual(content(many, pickupOpen: true).complicationLines(limit: 3).first, "🚗 Abholung offen")
    }

    func testATaskWithoutATimeShowsADot() {
        XCTAssertEqual(content([entry("t", nil, title: "Formular", task: true)]).complicationLines(limit: 3),
                       ["• Formular"])
    }

    func testWhatIsOverIsNotShownAnymore() {
        let lines = content([entry("a", "08:00", title: "Früh"), entry("b", "15:00", title: "Spät")], now: moment(12))
            .complicationLines(limit: 3)
        XCTAssertEqual(lines, ["15:00 Spät"])
    }

    func testAnEmptyDaySaysSo() {
        XCTAssertEqual(content([]).complicationLines(limit: 3), ["Nichts mehr geplant"])
    }

    func testAnEmptyDayOnAHolidayNamesTheHoliday() {
        XCTAssertEqual(content([], holiday: "Weihnachtsferien").complicationLines(limit: 3),
                       ["Ferien: Weihnachtsferien"])
    }

    func testAnOpenPickupOnAnOtherwiseEmptyDayIsTheOnlyLine() {
        XCTAssertEqual(content([], pickupOpen: true).complicationLines(limit: 3), ["🚗 Abholung offen"])
    }

    func testWithoutADaySnapshotTheWatchFaceAsksToOpenTheApp() {
        let none = WidgetContent.make(snapshot: nil, now: moment(8), limit: 8, calendar: calendar)
        XCTAssertEqual(none.complicationLines(limit: 3), ["App öffnen"])
    }

    func testTheCornerShowsTheSameShortLineAsTheInlineWidget() {
        let found = content([entry("a", "09:00", title: "Zahnarzt")])
        XCTAssertEqual(found.cornerLabel, found.inlineLine)
        XCTAssertEqual(found.cornerLabel, "09:00 Zahnarzt")
    }

    func testTheRoundComplicationCountsWhatIsLeft() {
        XCTAssertEqual(content([entry("a", "09:00"), entry("b", "11:00")]).circularCount, 2)
    }
}
