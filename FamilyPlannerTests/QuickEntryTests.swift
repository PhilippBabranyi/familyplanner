import XCTest
@testable import FamilyPlanner

/// "I type 500 g Tomaten into the field at the bottom of the list, press return, and type the next one."
final class QuickEntryTests: XCTestCase {
    private func read(_ text: String) -> [String]? {
        QuickEntry.draft(from: text).map { [$0.name, $0.quantity] }
    }

    func testTheAmountMayStandInFrontOfTheName() {
        XCTAssertEqual(read("3x Eier"), ["Eier", "3x"])
        XCTAssertEqual(read("3 x Eier"), ["Eier", "3 x"])
        XCTAssertEqual(read("500 g Tomaten"), ["Tomaten", "500 g"])
        XCTAssertEqual(read("500g Tomaten"), ["Tomaten", "500g"])
        XCTAssertEqual(read("1,5 l Milch"), ["Milch", "1,5 l"])
        XCTAssertEqual(read("1/2 Bund Petersilie"), ["Petersilie", "1/2 Bund"])
        XCTAssertEqual(read("2 Dosen gehackte Tomaten"), ["gehackte Tomaten", "2 Dosen"])
    }

    func testTheAmountMayStandBehindTheName() {
        XCTAssertEqual(read("Eier 6x"), ["Eier", "6x"])
        XCTAssertEqual(read("Tomaten 500 g"), ["Tomaten", "500 g"])
        XCTAssertEqual(read("Bio Butter 250G"), ["Bio Butter", "250G"])
    }

    func testANumberThatIsNoAmountStaysInTheName() {
        XCTAssertEqual(read("Pizza 4 Käse"), ["Pizza 4 Käse", ""])
        XCTAssertEqual(read("Batterien AA"), ["Batterien AA", ""])
        XCTAssertEqual(read("Regal 80 x 200"), ["Regal 80 x 200", ""])
        XCTAssertEqual(read("10 Eier"), ["10 Eier", ""])
        XCTAssertEqual(read("Glas"), ["Glas", ""])
        XCTAssertEqual(read("x Eier"), ["x Eier", ""], "without a number it is no amount")
    }

    func testAnAmountAloneIsTheName() {
        XCTAssertEqual(read("500g"), ["500g", ""])
        XCTAssertEqual(read("2 l"), ["2 l", ""])
    }

    func testAnEmptyLineIsNothingAndBlanksDoNotCount() {
        XCTAssertNil(read(""))
        XCTAssertNil(read("   \n"))
        XCTAssertEqual(read("  Mehl  "), ["Mehl", ""])
    }
}

/// "Three things one after the other, without anything closing or getting lost."
@MainActor
final class QuickAddTests: XCTestCase {
    private func shopping(_ source: DemoDataSource) async throws -> (ListsViewModel, CustomList) {
        let model = ListsViewModel(source: source)
        let made = await model.create(name: "Einkauf", kind: .shopping)
        let list = try XCTUnwrap(made)
        await model.open(list)
        return (model, list)
    }

    func testAnEntryIsSavedWithItsAmountUnderItsHeading() async throws {
        let source = DemoDataSource()
        let (model, list) = try await shopping(source)
        var changes = 0
        model.afterChange = { changes += 1 }
        let added = await model.quickAdd("500 g Tomaten", to: list)
        XCTAssertEqual(added?.name, "Tomaten")
        XCTAssertEqual(added?.quantity, "500 g")
        XCTAssertEqual(added?.section, ShoppingGroup.produce.rawValue)
        XCTAssertEqual(changes, 1, "the watch hears of it")
        let stored = try await source.loadListItems(listId: list.id)
        XCTAssertEqual(stored.map(\.name), ["Tomaten"], "it is saved, not only shown")
    }

    func testQuickTypingKeepsTheOrderEvenIfTheFirstOneTakesLonger() async throws {
        let source = DemoDataSource()
        let (model, list) = try await shopping(source)
        await source.setSlowAdd(.milliseconds(300))
        let tasks = ["Eier", "Butter", "Joghurt"].map { name in
            Task { _ = await model.quickAdd(name, to: list) }
        }
        for task in tasks { await task.value }
        XCTAssertEqual(model.content.items.map(\.name), ["Eier", "Butter", "Joghurt"])
        let stored = try await source.loadListItems(listId: list.id)
        XCTAssertEqual(stored.map(\.name), ["Eier", "Butter", "Joghurt"])
    }

    func testWhatCouldNotBeSavedIsReportedAndTheNextOneWorks() async throws {
        let source = DemoDataSource()
        let (model, list) = try await shopping(source)
        await source.setAddFails(true)
        let lost = await model.quickAdd("Eier", to: list)
        XCTAssertNil(lost, "the field gets its text back")
        XCTAssertNotNil(model.errorMessage)
        XCTAssertTrue(model.content.items.isEmpty)
        await source.setAddFails(false)
        let added = await model.quickAdd("Butter", to: list)
        XCTAssertEqual(added?.name, "Butter")
        XCTAssertNil(model.errorMessage)
    }

    func testAnEntryThatArrivesLateDoesNotAppearInAnotherList() async throws {
        let source = DemoDataSource()
        let (model, list) = try await shopping(source)
        let made = await model.create(name: "Packliste", kind: .packing)
        let packing = try XCTUnwrap(made)
        await source.setSlowAdd(.milliseconds(300))
        let late = Task { await model.quickAdd("Eier", to: list) }
        try await Task.sleep(for: .milliseconds(80))
        await model.open(packing)
        _ = await late.value
        XCTAssertTrue(model.content.items.isEmpty, "the packing list is open now")
        await model.open(list)
        XCTAssertEqual(model.content.items.map(\.name), ["Eier"], "it is on the list it was typed for")
    }

    func testAFoldedHeadingOpensWhenSomethingIsAddedToIt() {
        var folding = ListFolding()
        folding.toggle("Backen")
        folding.open("Backen")
        XCTAssertFalse(folding.isCollapsed("Backen"))
        folding.open("Backen")
        XCTAssertFalse(folding.isCollapsed("Backen"), "an open one stays open")
    }
}
