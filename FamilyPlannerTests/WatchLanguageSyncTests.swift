import XCTest
@testable import FamilyPlanner

/// "The watch has no language switch of its own — it follows the phone. The snapshot the phone sends carries the
/// chosen language, and it stays on the snapshot when a task is ticked off on the watch."
final class WatchLanguageSyncTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()
    private var now: Date {
        WeekBuilder.date(fromISO: "2026-12-03", calendar: calendar)?.addingTimeInterval(8 * 3600) ?? Date()
    }
    private let members = [Member(id: "m-alex", name: "Alex")]

    override func tearDown() {
        LanguageManager.shared.language = .de
        super.tearDown()
    }

    private func built() -> TodaySnapshot {
        TodaySnapshot.makeWithWeek(calendars: [CalendarData()], members: members, now: now, calendar: calendar)
    }

    func testTheSentSnapshotCarriesTheChosenLanguage() {
        LanguageManager.shared.language = .en
        XCTAssertEqual(built().language, "en")
        LanguageManager.shared.language = .de
        XCTAssertEqual(built().language, "de")
    }

    func testTickingATaskKeepsTheLanguageOnTheSnapshot() {
        LanguageManager.shared.language = .en
        let withTask = TodaySnapshot(
            dayTitle: "Donnerstag, 3. Dezember", madeAt: now, holiday: nil, pickup: nil,
            entries: [TodaySnapshot.Entry(
                id: "e1", time: nil, title: "T", who: nil, isTask: true, isDone: false, taskId: "t1"
            )],
            cash: nil, language: "en"
        )
        XCTAssertEqual(withTask.completing(taskId: "t1").language, "en",
                       "completing a task must not drop the language the watch relies on")
    }

    func testOlderSnapshotsWithoutLanguageDecodeAsGermanFallback() {
        // A snapshot encoded before the language field existed has no "language" key.
        let legacy = #"{"dayTitle":"Freitag","madeAt":0,"holiday":null,"pickup":null,"entries":[],"cash":null}"#
        let data = Data(legacy.utf8)
        let decoded = try? JSONDecoder().decode(TodaySnapshot.self, from: data)
        XCTAssertNotNil(decoded)
        XCTAssertNil(decoded?.language, "an older snapshot has no language; the watch then shows German")
    }
}
