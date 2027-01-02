import XCTest
@testable import FamilyPlanner

/// "When I switch the app to English, the widget, the watch complication and the shared snapshot lines are English
/// too; in German they read exactly as before."
final class WidgetShareLanguageTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()

    override func tearDown() {
        LanguageManager.shared.language = .de
        super.tearDown()
    }

    private func moment(_ hour: Int, _ minute: Int = 0) -> Date {
        let start = WeekBuilder.date(fromISO: "2026-12-18", calendar: calendar) ?? Date()
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: start) ?? start
    }

    private func entry(_ id: String, _ time: String?, task: Bool = false) -> TodaySnapshot.Entry {
        TodaySnapshot.Entry(id: id, time: time, title: "T-\(id)", who: nil, isTask: task, isDone: false)
    }

    private func snapshot(
        entries: [TodaySnapshot.Entry], pickupOpen: Bool? = nil, holiday: String? = nil, away: String? = nil
    ) -> TodaySnapshot {
        TodaySnapshot(
            dayTitle: "Freitag, 18. Dezember", madeAt: moment(7), holiday: holiday,
            pickup: pickupOpen == nil ? nil : "15:20", entries: entries, cash: nil,
            pickupOpen: pickupOpen, away: away
        )
    }

    private func content(
        entries: [TodaySnapshot.Entry], pickupOpen: Bool? = nil, holiday: String? = nil
    ) -> WidgetContent {
        WidgetContent.make(
            snapshot: snapshot(entries: entries, pickupOpen: pickupOpen, holiday: holiday),
            now: moment(8), limit: 8, calendar: calendar
        )
    }

    // MARK: - Home/Lock screen widget line

    func testInlineLineSwitchesToEnglish() {
        LanguageManager.shared.language = .en
        XCTAssertEqual(content(entries: [], pickupOpen: true).inlineLine, "🚗 Pickup open")
        XCTAssertEqual(content(entries: []).inlineLine, "Nothing left")
        XCTAssertEqual(content(entries: [], holiday: "Winterferien").inlineLine, "Holiday: Winterferien")
        let noData = WidgetContent.make(snapshot: nil, now: moment(8), limit: 8, calendar: calendar)
        XCTAssertEqual(noData.inlineLine, "Open app")
    }

    func testInlineLineStaysGermanByDefault() {
        XCTAssertEqual(content(entries: [], pickupOpen: true).inlineLine, "🚗 Abholung offen")
        XCTAssertEqual(content(entries: []).inlineLine, "Nichts mehr geplant")
    }

    // MARK: - Watch complication lines

    func testComplicationLinesSwitchToEnglish() {
        LanguageManager.shared.language = .en
        XCTAssertEqual(content(entries: [], pickupOpen: true).complicationLines(limit: 3), ["🚗 Pickup open"])
        XCTAssertEqual(content(entries: []).complicationLines(limit: 3), ["Nothing left"])
        XCTAssertEqual(
            content(entries: [], holiday: "Weihnachtsferien").complicationLines(limit: 3),
            ["Holiday: Weihnachtsferien"]
        )
        let noData = WidgetContent.make(snapshot: nil, now: moment(8), limit: 8, calendar: calendar)
        XCTAssertEqual(noData.complicationLines(limit: 3), ["Open app"])
    }

    // MARK: - Snapshot overview (week on the watch)

    func testOverviewSwitchesToEnglish() {
        LanguageManager.shared.language = .en
        XCTAssertEqual(snapshot(entries: [entry("a", "09:00")], pickupOpen: true).overview, "1 entry · Pickup")
        XCTAssertEqual(snapshot(entries: [entry("a", nil), entry("b", nil)]).overview, "2 entries")
        XCTAssertEqual(snapshot(entries: []).overview, "Nothing planned")
        XCTAssertEqual(snapshot(entries: [], away: "Abwesend · Sam").overview, "Away")
        XCTAssertEqual(snapshot(entries: [], holiday: "Osterferien").overview, "Holiday: Osterferien")
    }

    func testOverviewStaysGermanByDefault() {
        XCTAssertEqual(snapshot(entries: [entry("a", "09:00")], pickupOpen: true).overview, "1 Eintrag · Abholung")
        XCTAssertEqual(snapshot(entries: []).overview, "Nichts geplant")
    }

    // MARK: - Stale hint on the watch

    func testStaleHintSwitchesToEnglish() {
        LanguageManager.shared.language = .en
        let made = moment(8)
        let sameDay = StaleHint.text(madeAt: made, now: moment(20), calendar: calendar)
        XCTAssertTrue(sameDay.hasPrefix("As of"), sameDay)
        XCTAssertTrue(sameDay.hasSuffix("Open the app on your iPhone."), sameDay)
    }

    func testStaleHintStaysGermanByDefault() {
        let made = moment(8)
        let sameDay = StaleHint.text(madeAt: made, now: moment(20), calendar: calendar)
        XCTAssertTrue(sameDay.hasSuffix("Öffne die App auf dem iPhone."), sameDay)
    }
}
