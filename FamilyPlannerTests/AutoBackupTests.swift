import XCTest
@testable import FamilyPlanner

/// "The app saves a backup by itself once a week, and keeps the last few."
final class AutoBackupTests: XCTestCase {
    private var folder: URL!
    private var backup: AutoBackup!
    // 2026-12-18 12:00 UTC
    private let today = Date(timeIntervalSince1970: 1_797_595_200)

    override func setUp() {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        backup = AutoBackup(directory: folder)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    private func daysAgo(_ days: Double) -> Date { today.addingTimeInterval(-days * 24 * 3600) }

    func testWithoutAnyBackupOneIsMadeAtOnce() async throws {
        let url = await backup.runIfDue(source: DemoDataSource(), now: today)
        XCTAssertNotNil(url)
        XCTAssertEqual(backup.files().count, 1)
    }

    func testTheFileIsAReadableBackup() async throws {
        let made = await backup.runIfDue(source: DemoDataSource(), now: today)
        let url = try XCTUnwrap(made)
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
        XCTAssertEqual(json?["app"] as? String, "Familienplaner")
        XCTAssertFalse((json?["calendar"] as? [Any] ?? []).isEmpty)
    }

    func testAYoungBackupIsLeftAlone() async {
        await backup.runIfDue(source: DemoDataSource(), now: daysAgo(3))
        let second = await backup.runIfDue(source: DemoDataSource(), now: today)
        XCTAssertNil(second)
        XCTAssertEqual(backup.files().count, 1)
    }

    func testAWeekOldBackupIsReplacedByANewOne() async {
        await backup.runIfDue(source: DemoDataSource(), now: daysAgo(7))
        let second = await backup.runIfDue(source: DemoDataSource(), now: today)
        XCTAssertNotNil(second)
        XCTAssertEqual(backup.files().count, 2)
    }

    func testOnlyTheNewestEightAreKept() async {
        for week in stride(from: 12, through: 0, by: -1) {
            await backup.runIfDue(source: DemoDataSource(), now: daysAgo(Double(week) * 7))
        }
        let files = backup.files()
        XCTAssertEqual(files.count, AutoBackup.keep)
        XCTAssertEqual(files.first?.url.lastPathComponent, FamilyBackup.fileName(now: today))
    }

    func testWhenDataCannotBeReadNothingIsWrittenAndOldFilesStay() async {
        await backup.runIfDue(source: DemoDataSource(), now: daysAgo(10))
        let result = await backup.runIfDue(source: FailingSource(), now: today)
        XCTAssertNil(result)
        XCTAssertEqual(backup.files().count, 1)
    }

    func testOtherFilesInTheFolderAreNotTouched() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let note = folder.appendingPathComponent("notiz.txt")
        try Data("x".utf8).write(to: note)
        for week in stride(from: 10, through: 0, by: -1) {
            await backup.runIfDue(source: DemoDataSource(), now: daysAgo(Double(week) * 7))
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: note.path))
    }
}
