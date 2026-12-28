import XCTest
@testable import FamilyPlanner

/// "What the app leaves for the widget arrives unchanged; a missing folder or broken file never crashes anything."
final class SnapshotStoreTests: XCTestCase {
    private func temporaryFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder
    }

    private let sample = TodaySnapshot(
        dayTitle: "Freitag, 18. Dezember", madeAt: Date(timeIntervalSince1970: 1_766_000_000), holiday: nil,
        pickup: "Abholung Kim 15:20 · Sam",
        entries: [
            TodaySnapshot.Entry(id: "a", time: "09:00", title: "Schwimmen", who: nil, isTask: false, isDone: false)
        ],
        cash: nil
    )

    func testWhatWasSavedIsReadBackUnchanged() throws {
        let store = SnapshotStore(directory: try temporaryFolder())
        store.save(try JSONEncoder().encode(sample))
        XCTAssertEqual(store.load(), sample)
    }

    func testTheNewestSnapshotReplacesTheOldOne() throws {
        let store = SnapshotStore(directory: try temporaryFolder())
        store.save(try JSONEncoder().encode(sample))
        let newer = TodaySnapshot(
            dayTitle: "Samstag, 19. Dezember", madeAt: sample.madeAt, holiday: nil, pickup: nil, entries: [], cash: nil
        )
        store.save(try JSONEncoder().encode(newer))
        XCTAssertEqual(store.load()?.dayTitle, "Samstag, 19. Dezember")
    }

    func testNothingSavedAndGarbageGiveNilInsteadOfACrash() throws {
        let folder = try temporaryFolder()
        let store = SnapshotStore(directory: folder)
        XCTAssertNil(store.load(), "nothing saved yet")
        try Data([1, 2, 3]).write(to: folder.appendingPathComponent(SnapshotStore.fileName))
        XCTAssertNil(store.load(), "a broken file is ignored")
    }

    func testWithoutASharedFolderSavingAndLoadingDoNothing() {
        let store = SnapshotStore(directory: nil)
        store.save(Data([1]))
        XCTAssertNil(store.load())
    }
}
