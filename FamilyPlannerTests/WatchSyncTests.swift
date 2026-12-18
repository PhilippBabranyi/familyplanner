import XCTest
@testable import FamilyPlanner

private final class FakeSender: WatchContextSending {
    var sent: [Data] = []
    func send(_ data: Data) { sent.append(data) }
}

/// "Whenever the week is loaded on the phone, the watch gets today's list."
final class WatchSyncTests: XCTestCase {
    private let calendar = WeekBuilder.calendar()

    private func today() -> Date {
        WeekBuilder.date(fromISO: "2026-12-03", calendar: calendar)?.addingTimeInterval(8 * 3600) ?? Date()
    }

    func testTheWatchGetsTodaysSnapshotAfterALoad() throws {
        var data = CalendarData()
        data.items = [StoredCalendarItem(id: "a", title: "Schwimmen", startsOn: "2026-12-03", time: .at(9, 0))]
        let sender = FakeSender()
        WatchSync.push(calendars: [data], members: [], now: today(), using: sender)
        XCTAssertEqual(sender.sent.count, 1)
        let snapshot = try JSONDecoder().decode(TodaySnapshot.self, from: try XCTUnwrap(sender.sent.first))
        XCTAssertEqual(snapshot.entries.map(\.title), ["Schwimmen"])
    }

    func testTheWidgetGetsTheSameSnapshotAndIsToldToReload() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        var data = CalendarData()
        data.items = [StoredCalendarItem(id: "a", title: "Schwimmen", startsOn: "2026-12-03", time: .at(9, 0))]
        var reloads = 0
        WatchSync.push(
            calendars: [data], members: [], now: today(), using: FakeSender(),
            widgetStore: SnapshotStore(directory: folder), reloadWidgets: { reloads += 1 }
        )
        XCTAssertEqual(reloads, 1)
        XCTAssertEqual(SnapshotStore(directory: folder).load()?.entries.map(\.title), ["Schwimmen"])
    }

    func testTheWatchSideReadsWhatThePhoneSent() throws {
        let sender = FakeSender()
        WatchSync.push(calendars: [CalendarData()], members: [], now: today(), using: sender)
        let context = [TodaySnapshot.contextKey: try XCTUnwrap(sender.sent.first)]
        XCTAssertEqual(TodaySnapshot.decode(context: context)?.dayTitle, "Donnerstag, 3. Dezember")
    }

    func testGarbageFromTheWireIsIgnoredOnTheWatch() {
        XCTAssertNil(TodaySnapshot.decode(context: [TodaySnapshot.contextKey: Data([1, 2, 3])]))
        XCTAssertNil(TodaySnapshot.decode(context: [:]))
    }

    func testSnapshotsAreOldAfterAFewHours() {
        let made = today()
        let snapshot = TodaySnapshot(
            dayTitle: "x", madeAt: made, holiday: nil, pickup: nil, entries: [], cash: nil
        )
        XCTAssertFalse(snapshot.isStale(at: made.addingTimeInterval(60 * 60)))
        XCTAssertTrue(snapshot.isStale(at: made.addingTimeInterval(7 * 60 * 60)))
    }
}
