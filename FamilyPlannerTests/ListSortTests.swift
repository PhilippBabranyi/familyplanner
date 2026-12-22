import XCTest
@testable import FamilyPlanner

/// "On a button press the AI sorts the list: I see what it wants to do first, and only then it happens."
@MainActor
final class ListSortTests: XCTestCase {
    private func item(_ id: String, _ name: String = "", section: String = "", done: Bool = false) -> CustomListItem {
        CustomListItem(id: id, name: name.isEmpty ? id : name, section: section, isDone: done)
    }

    private func place(_ pairs: [(String, String)]) -> [ListItemPlacement] {
        pairs.map { ListItemPlacement(id: $0.0, section: $0.1) }
    }

    private func proposal(_ pairs: [(String, String)], merges: [ListSortMerge] = []) -> ListSortProposal {
        ListSortProposal(placements: place(pairs), merges: merges)
    }

    private func ids(_ content: CustomListContent) -> [String] { content.items.map(\.id) }

    // MARK: What the AI gets

    func testOnlyOpenItemsAreSentToTheAI() {
        let content = CustomListContent(items: [item("a", section: "Obst"), item("b", done: true), item("c")])
        XCTAssertEqual(content.sortRequestItems.map(\.id), ["a", "c"])
        XCTAssertEqual(content.sortRequestItems.first?.section, "Obst")
    }

    // MARK: The proposal

    func testItemsGetTheProposedOrderAndHeadings() {
        let content = CustomListContent(items: [item("a"), item("b"), item("c")])
        let after = content.applying(proposal([("c", "Milch"), ("a", "Obst"), ("b", "Obst")]))
        XCTAssertEqual(ids(after), ["c", "a", "b"])
        XCTAssertEqual(after.items.map(\.section), ["Milch", "Obst", "Obst"])
    }

    func testTickedOffItemsStayBehindTheOpenOnesUnchanged() {
        let content = CustomListContent(items: [item("a"), item("done", section: "Obst", done: true), item("b")])
        let after = content.applying(proposal([("done", "Haushalt"), ("b", "X"), ("a", "Y")]))
        XCTAssertEqual(ids(after), ["b", "a", "done"])
        XCTAssertEqual(after.items.last?.section, "Obst", "a ticked-off item is not touched")
        XCTAssertTrue(after.items.last?.isDone ?? false)
    }

    func testAnItemTheProposalForgotIsKeptAtTheEnd() {
        let content = CustomListContent(items: [item("a"), item("b", section: "Obst")])
        let after = content.applying(proposal([("a", "Milch")]))
        XCTAssertEqual(ids(after), ["a", "b"])
        XCTAssertEqual(after.items.last?.section, "Obst")
    }

    func testAnUnknownItemOrAnItemTwiceIsIgnored() {
        let content = CustomListContent(items: [item("a"), item("b")])
        let after = content.applying(proposal([("zzz", "X"), ("a", "Y"), ("a", "Z"), ("b", "Y")]))
        XCTAssertEqual(ids(after), ["a", "b"])
        XCTAssertEqual(after.items.first?.section, "Y")
    }

    func testAllgemeinIsStoredAsNoHeading() {
        let content = CustomListContent(items: [item("a", section: "Obst")])
        XCTAssertEqual(content.applying(proposal([("a", "Allgemein")])).items.first?.section, "")
    }

    // MARK: Doubles

    private let tomatoes = ListSortMerge(keepId: "a", removeIds: ["b"], name: "Tomaten", quantity: "3")

    func testDoublesAreMergedIntoOneItemWithTheNewAmount() {
        let content = CustomListContent(items: [item("a", "Tomaten"), item("b", "2 Tomaten"), item("c")])
        let sorted = proposal([("a", "Obst"), ("c", "X")], merges: [tomatoes])
        let after = content.applying(sorted)
        XCTAssertEqual(ids(after), ["a", "c"])
        XCTAssertEqual(after.items.first?.quantity, "3")
        XCTAssertEqual(content.removedIds(by: sorted), ["b"])
    }

    func testAMergeWithoutAnAmountKeepsTheOldAmount() {
        var first = item("a", "Milch")
        first.quantity = "1 l"
        let content = CustomListContent(items: [first, item("b", "Milch")])
        let merge = ListSortMerge(keepId: "a", removeIds: ["b"], name: "Milch", quantity: "")
        XCTAssertEqual(content.applying(proposal([("a", "X")], merges: [merge])).items.first?.quantity, "1 l")
    }

    func testAMergeNeverTouchesTickedOffItems() {
        let content = CustomListContent(items: [item("a", "Tomaten"), item("b", "Tomaten", done: true)])
        let after = content.applying(proposal([("a", "X")], merges: [tomatoes]))
        XCTAssertEqual(ids(after), ["a", "b"], "the ticked-off one is not a double of an open one")
    }

    func testAMergeOfUnknownItemsChangesNothing() {
        let content = CustomListContent(items: [item("a")])
        let merge = ListSortMerge(keepId: "zzz", removeIds: ["a"], name: "?", quantity: "")
        XCTAssertEqual(ids(content.applying(proposal([("a", "X")], merges: [merge]))), ["a"])
    }

    // MARK: Preview

    func testThePreviewShowsHeadingsInOrderWithAmounts() {
        var milk = item("m", "Milch", section: "Kühlregal")
        milk.quantity = "2 l"
        let content = CustomListContent(items: [item("a", "Apfel"), milk])
        let sections = content.previewSections(for: proposal([("m", "Kühlregal"), ("a", "Obst")]))
        XCTAssertEqual(sections.map(\.title), ["Kühlregal", "Obst"])
        XCTAssertEqual(sections.first?.names, ["2 l Milch"])
    }

    func testAProposalThatChangesNothingIsRecognised() {
        let content = CustomListContent(items: [item("a", section: "Obst"), item("b", section: "Obst")])
        XCTAssertFalse(content.isChanged(by: proposal([("a", "Obst"), ("b", "Obst")])))
        XCTAssertTrue(content.isChanged(by: proposal([("b", "Obst"), ("a", "Obst")])))
    }

    // MARK: Asking and saving

    private struct Fixture {
        let model: ListsViewModel
        let demo: DemoDataSource
        let list: CustomList
    }

    private func shopping(_ names: [String]) async throws -> Fixture {
        let demo = DemoDataSource()
        let list = try await demo.createList(name: "Einkauf", kind: .shopping)
        for name in names { _ = try await demo.addListItem(listId: list.id, draft: CustomListItemDraft(name: name)) }
        let model = ListsViewModel(source: demo)
        await model.open(list)
        return Fixture(model: model, demo: demo, list: list)
    }

    func testAskingChangesNothingUntilThePersonAgrees() async throws {
        let fixture = try await shopping(["Tomaten", "Mehl"])
        let (model, demo) = (fixture.model, fixture.demo)
        await demo.setSortAnswer(.success(proposal([("zzz", "X")])))
        let before = model.content.items.map(\.name)
        await model.proposeSort(for: fixture.list)
        XCTAssertEqual(model.content.items.map(\.name), before)
        let stored = try await demo.loadListItems(listId: fixture.list.id)
        XCTAssertEqual(stored.map(\.name), before)
    }

    func testAgreeingSavesOrderHeadingsAndMerges() async throws {
        let fixture = try await shopping(["Tomaten", "Tomaten", "Mehl"])
        let (model, demo, list) = (fixture.model, fixture.demo, fixture.list)
        await model.proposeSort(for: list)
        XCTAssertNotNil(model.sortProposal)
        await model.applySort()
        XCTAssertNil(model.sortProposal)
        let stored = try await demo.loadListItems(listId: list.id)
        XCTAssertEqual(stored.map(\.name), ["Mehl", "Tomaten"], "sorted by the demo, the double is gone")
        XCTAssertEqual(model.content.items.map(\.name), ["Mehl", "Tomaten"])
    }

    func testCancellingChangesNothing() async throws {
        let fixture = try await shopping(["Tomaten", "Mehl"])
        let (model, demo, list) = (fixture.model, fixture.demo, fixture.list)
        await model.proposeSort(for: list)
        model.discardSort()
        await model.applySort()
        let stored = try await demo.loadListItems(listId: list.id)
        XCTAssertEqual(stored.map(\.name), ["Tomaten", "Mehl"])
    }

    func testWithoutAProposalTheAIFailureIsTold() async throws {
        let fixture = try await shopping(["Tomaten", "Mehl"])
        await fixture.demo.setSortAnswer(.success(nil))
        await fixture.model.proposeSort(for: fixture.list)
        XCTAssertNil(fixture.model.sortProposal)
        XCTAssertNotNil(fixture.model.errorMessage)
        await fixture.demo.setSortAnswer(.failure(DataSourceError.unsupported))
        await fixture.model.proposeSort(for: fixture.list)
        XCTAssertNotNil(fixture.model.errorMessage)
    }

    func testAListThatIsAlreadySortedSaysSo() async throws {
        let fixture = try await shopping(["Tomaten", "Mehl"])
        await fixture.demo.setSortAnswer(.success(proposal([("x", "Y")])))
        await fixture.model.proposeSort(for: fixture.list)
        XCTAssertNil(fixture.model.sortProposal)
        XCTAssertEqual(fixture.model.notice, "Die Liste ist schon gut sortiert.")
    }

    func testOneItemIsNothingToSort() async throws {
        let fixture = try await shopping(["Tomaten"])
        await fixture.model.proposeSort(for: fixture.list)
        XCTAssertNil(fixture.model.sortProposal)
        XCTAssertEqual(fixture.model.notice, "Es gibt nichts zu sortieren.")
    }

    func testAFailedSaveShowsWhatIsReallySaved() async throws {
        let fixture = try await shopping(["Tomaten", "Mehl"])
        let (model, demo, list) = (fixture.model, fixture.demo, fixture.list)
        await model.proposeSort(for: list)
        await demo.setReorderFails(true)
        await model.applySort()
        XCTAssertNotNil(model.errorMessage)
        XCTAssertEqual(model.content.items.map(\.name), ["Tomaten", "Mehl"])
    }

    func testSortingTellsTheWatch() async throws {
        let fixture = try await shopping(["Tomaten", "Mehl"])
        var told = 0
        fixture.model.afterChange = { told += 1 }
        await fixture.model.proposeSort(for: fixture.list)
        XCTAssertEqual(told, 0, "only asking tells nobody")
        await fixture.model.applySort()
        XCTAssertEqual(told, 1)
    }

    // MARK: The answer of the function

    func testTheAnswerOfTheFunctionIsReadAsAProposal() throws {
        let json = """
        {"sorted":{"placements":[{"id":"a","section":"Obst"}],
        "merges":[{"keepId":"a","removeIds":["b"],"name":"Tomaten","quantity":"3"}]}}
        """
        let answer = try JSONDecoder().decode(ListSortAnswer.self, from: Data(json.utf8))
        XCTAssertEqual(answer.sorted?.placements.first?.section, "Obst")
        XCTAssertEqual(answer.sorted?.merges.first?.removeIds, ["b"])
        let none = try JSONDecoder().decode(ListSortAnswer.self, from: Data(#"{"sorted":null}"#.utf8))
        XCTAssertNil(none.sorted)
    }
}
