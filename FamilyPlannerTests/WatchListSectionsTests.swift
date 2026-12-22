import XCTest
@testable import FamilyPlanner

/// "On the watch the shopping list has the same headings as in the app."
@MainActor
final class WatchListSectionsTests: XCTestCase {
    private func list(_ id: String, _ name: String, _ kind: CustomListKind = .general) -> CustomList {
        CustomList(id: id, name: name, kind: kind)
    }

    private func item(_ id: String, _ name: String, section: String = "", done: Bool = false) -> CustomListItem {
        CustomListItem(id: id, name: name, section: section, isDone: done)
    }

    private func watchLists(_ pairs: [(CustomList, [CustomListItem])]) -> [TodaySnapshot.WatchList] {
        TodaySnapshot.watchLists(pairs.map { (list: $0.0, items: $0.1) })
    }

    func testTheLinesCarryTheHeadingsOfTheApp() {
        let items = [
            item("a", "Mehl", section: "Backen"), item("b", "Tomaten", section: "Obst & Gemüse"),
            item("c", "Zucker", section: "Backen")
        ]
        let lines = watchLists([(list("e", "Einkauf", .shopping), items)]).first?.lines ?? []
        XCTAssertEqual(lines.map(\.name), ["Mehl", "Zucker", "Tomaten"], "same order as in the app: by heading")
        XCTAssertEqual(lines.map(\.section), ["Backen", "Backen", "Obst & Gemüse"])
    }

    func testAListWithoutHeadingsSendsNone() {
        let lines = watchLists([(list("w", "Weihnachten"), [item("a", "Kerzen")])]).first?.lines ?? []
        XCTAssertEqual(lines.map(\.section), [nil])
    }

    func testTickedItemsBringNoHeadingToTheWatch() {
        let items = [item("a", "Mehl", section: "Backen", done: true), item("b", "Tomaten", section: "Obst & Gemüse")]
        let lines = watchLists([(list("e", "Einkauf", .shopping), items)]).first?.lines ?? []
        XCTAssertEqual(lines.map(\.section), ["Obst & Gemüse"], "a heading with nothing open is not shown")
    }

    func testTheWatchGroupsNeighbouringLinesUnderOneHeading() {
        let lines = [
            TodaySnapshot.ListLine(id: "a", name: "Mehl", section: "Backen"),
            TodaySnapshot.ListLine(id: "b", name: "Zucker", section: "Backen"),
            TodaySnapshot.ListLine(id: "c", name: "Tomaten", section: "Obst & Gemüse"),
            TodaySnapshot.ListLine(id: "d", name: "Seife")
        ]
        let blocks = TodaySnapshot.blocks(of: lines)
        XCTAssertEqual(blocks.map { $0.heading }, ["Backen", "Obst & Gemüse", nil])
        XCTAssertEqual(blocks.map { $0.lines.count }, [2, 1, 1])
        XCTAssertTrue(TodaySnapshot.blocks(of: []).isEmpty)
    }

    func testAnOldSnapshotWithoutHeadingsStillReads() throws {
        let json = #"{"id":"a","name":"Kerzen","quantity":""}"#
        let line = try JSONDecoder().decode(TodaySnapshot.ListLine.self, from: Data(json.utf8))
        XCTAssertNil(line.section)
    }

    func testTheHeadingSurvivesTheTripToTheWatch() throws {
        let line = TodaySnapshot.ListLine(id: "a", name: "Mehl", section: "Backen")
        let back = try JSONDecoder().decode(TodaySnapshot.ListLine.self, from: JSONEncoder().encode(line))
        XCTAssertEqual(back.section, "Backen")
    }
}
