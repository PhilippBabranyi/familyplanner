import XCTest
@testable import FamilyPlanner

/// "A note on an appointment ('Buch mitnehmen') also shows on the watch."
final class TodaySnapshotNoteTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()
    private var now: Date {
        WeekBuilder.date(fromISO: "2026-12-03", calendar: calendar)?.addingTimeInterval(8 * 3600) ?? Date()
    }

    private func entries(note: String?) -> [TodaySnapshot.Entry] {
        var stored = StoredCalendarItem(
            id: "a", title: "Bücherei", startsOn: "2026-12-03", time: TimeOfDay(databaseValue: "16:00") ?? .at(16, 0)
        )
        stored.note = note
        var data = CalendarData()
        data.items = [stored]
        return TodaySnapshot.make(calendars: [data], members: [], now: now).entries
    }

    func testTheNoteOfAnAppointmentGoesToTheWatch() {
        XCTAssertEqual(entries(note: "Buch mitnehmen").first?.note, "Buch mitnehmen")
    }

    func testNoNoteMeansNil() {
        XCTAssertNil(entries(note: nil).first?.note)
    }

    func testABlankNoteMeansNil() {
        XCTAssertNil(entries(note: "  \n ").first?.note)
    }

    func testTheNoteIsTrimmed() {
        XCTAssertEqual(entries(note: "  Karte  ").first?.note, "Karte")
    }

    func testTheNoteSurvivesTheWatchTransfer() throws {
        let snapshot = TodaySnapshot(
            dayTitle: "Donnerstag", madeAt: Date(timeIntervalSince1970: 0), holiday: nil, pickup: nil,
            entries: [.init(
                id: "a", time: "16:00", title: "Bücherei", who: nil, isTask: false, isDone: false,
                note: "Buch mitnehmen"
            )], cash: nil
        )
        let data = try JSONEncoder().encode(snapshot)
        let back = try JSONDecoder().decode(TodaySnapshot.self, from: data)
        XCTAssertEqual(back.entries.first?.note, "Buch mitnehmen")
    }

    func testAnOldSnapshotWithoutNotesStillLoads() throws {
        let json = """
        {"dayTitle":"Do","madeAt":0,"entries":[{"id":"a","time":"16:00","title":"X","isTask":false,"isDone":false}]}
        """
        let back = try JSONDecoder().decode(TodaySnapshot.self, from: Data(json.utf8))
        XCTAssertNil(back.entries.first?.note)
    }
}
