import XCTest
@testable import FamilyPlanner

/// "With one tap I get all our data as a file I can keep."
final class BackupTests: XCTestCase {
    private let moment = Date(timeIntervalSince1970: 1_796_000_000)

    private func backup() async throws -> [String: Any] {
        let data = try await FamilyBackup.make(from: DemoDataSource(), now: moment)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func titles(_ key: String, in file: [String: Any], field: String = "title") -> [String] {
        (file[key] as? [[String: Any]] ?? []).compactMap { $0[field] as? String }
    }

    func testTheFileSaysWhatItIsAndWhenItWasMade() async throws {
        let file = try await backup()
        XCTAssertEqual(file["app"] as? String, "Familienplaner")
        XCTAssertEqual(file["version"] as? Int, 2)
        XCTAssertEqual(file["createdAt"] as? String, ISO8601DateFormatter().string(from: moment))
    }

    func testAllCalendarEntriesAreInIt() async throws {
        let file = try await backup()
        XCTAssertTrue(titles("calendar", in: file).contains("Zahnarzt anrufen"))
        XCTAssertTrue(titles("calendar", in: file).contains("Haushaltshilfe kommt"))
    }

    func testEntryDetailsAreKept() async throws {
        let file = try await backup()
        let entries = file["calendar"] as? [[String: Any]] ?? []
        let helper = try XCTUnwrap(entries.first { $0["title"] as? String == "Haushaltshilfe kommt" })
        XCTAssertEqual(helper["startsOn"] as? String, "2026-11-24")
        XCTAssertEqual(helper["time"] as? String, "16:00")
        XCTAssertEqual(helper["cashCents"] as? Int, 4000)
    }

    func testOpenAndFinishedTasksAreInIt() async throws {
        let file = try await backup()
        let names = titles("tasks", in: file)
        XCTAssertTrue(names.contains("Geschenk für Oma besorgen"))
        XCTAssertTrue(names.contains("Blumen kaufen"))
        let tasks = file["tasks"] as? [[String: Any]] ?? []
        let done = tasks.first { $0["title"] as? String == "Blumen kaufen" }
        XCTAssertEqual(done?["status"] as? String, "done")
    }

    func testTheListsAreInItWithTheirItems() async throws {
        let demo = DemoDataSource()
        let list = try await demo.createList(name: "Einkauf", kind: .shopping)
        _ = try await demo.addListItem(
            listId: list.id, draft: CustomListItemDraft(name: "Tomaten", quantity: "500 g", section: "Obst & Gemüse")
        )
        let data = try await FamilyBackup.make(from: demo, now: moment)
        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let lists = file["lists"] as? [[String: Any]] ?? []
        XCTAssertEqual(lists.first?["name"] as? String, "Einkauf")
        XCTAssertEqual(lists.first?["kind"] as? String, "shopping")
        let first = try XCTUnwrap(lists.first)
        XCTAssertEqual(titles("items", in: first, field: "name"), ["Tomaten"])
    }

    func testABackupWithoutListsHasAnEmptyListArray() async throws {
        let file = try await backup()
        XCTAssertEqual((file["lists"] as? [Any])?.count, 0)
    }

    func testThePickupTimesAreInIt() async throws {
        let file = try await backup()
        let pickups = file["pickups"] as? [[String: Any]] ?? []
        let thursday = pickups.first { $0["weekday"] as? String == "Do" }
        XCTAssertEqual(thursday?["time"] as? String, "16:20")
        XCTAssertEqual(thursday?["child"] as? String, "Kim")
    }

    func testTheFileNameHasTheDay() {
        let day = Date(timeIntervalSince1970: 1_796_000_000)
        XCTAssertTrue(FamilyBackup.fileName(now: day).hasPrefix("familienplaner-backup-2026-"))
        XCTAssertTrue(FamilyBackup.fileName(now: day).hasSuffix(".json"))
    }
}
