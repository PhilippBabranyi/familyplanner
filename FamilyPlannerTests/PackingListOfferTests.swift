import XCTest
@testable import FamilyPlanner

/// "I enter a trip and the app asks whether I want a packing list, new or as a copy of an older one."
@MainActor
final class PackingListOfferTests: XCTestCase {
    private func model(_ source: DemoDataSource) -> WeekViewModel {
        WeekViewModel(source: source)
    }

    func testTheListIsNamedAfterTheTrip() {
        XCTAssertEqual(PackingList.name(forTrip: "Skiurlaub"), "Packliste Skiurlaub")
        XCTAssertEqual(PackingList.name(forTrip: "  Ostsee \n"), "Packliste Ostsee")
    }

    func testATripWithoutNameGivesPackingListAbwesend() {
        XCTAssertEqual(PackingList.name(forTrip: ""), "Packliste Abwesend")
        XCTAssertEqual(PackingList.name(forTrip: "   "), "Packliste Abwesend")
    }

    func testANewPackingListIsEmptyAndAppearsInTheLists() async throws {
        let source = DemoDataSource()
        let saved = await model(source).createPackingList(forTrip: "Skiurlaub")
        XCTAssertTrue(saved)
        let lists = try await source.loadLists()
        let made = try XCTUnwrap(lists.first { $0.name == "Packliste Skiurlaub" })
        let items = try await source.loadListItems(listId: made.id)
        XCTAssertTrue(items.isEmpty)
    }

    func testACopyHasTheItemsOfTheTemplateButNothingTickedOff() async throws {
        let source = DemoDataSource()
        let template = try await source.createList(name: "Sommer")
        let sunscreen = try await source.addListItem(
            listId: template.id, draft: CustomListItemDraft(name: "Sonnencreme", quantity: "2", section: "Bad")
        )
        _ = try await source.addListItem(listId: template.id, draft: CustomListItemDraft(name: "Badehose"))
        try await source.setListItemDone(id: sunscreen.id, done: true)

        let saved = await model(source).createPackingList(forTrip: "Ostsee", copying: template)
        XCTAssertTrue(saved)

        let lists = try await source.loadLists()
        let copy = try XCTUnwrap(lists.first { $0.name == "Packliste Ostsee" })
        let items = try await source.loadListItems(listId: copy.id)
        XCTAssertEqual(items.map(\.name).sorted(), ["Badehose", "Sonnencreme"])
        XCTAssertTrue(items.allSatisfy { !$0.isDone })
        XCTAssertEqual(items.first { $0.name == "Sonnencreme" }?.quantity, "2")
    }

    func testTheTemplateStaysAsItWas() async throws {
        let source = DemoDataSource()
        let template = try await source.createList(name: "Sommer")
        let item = try await source.addListItem(listId: template.id, draft: CustomListItemDraft(name: "Hut"))
        try await source.setListItemDone(id: item.id, done: true)
        await model(source).createPackingList(forTrip: "Ostsee", copying: template)
        let after = try await source.loadListItems(listId: template.id)
        XCTAssertEqual(after.count, 1)
        XCTAssertTrue(after[0].isDone)
    }

    func testAllExistingListsAreOfferedAsTemplates() async throws {
        let source = DemoDataSource()
        _ = try await source.createList(name: "Sommer")
        _ = try await source.createList(name: "Winter")
        let names = await model(source).packingTemplates().map(\.name)
        XCTAssertEqual(Set(names), ["Sommer", "Winter"])
    }

    func testWhenNothingCanBeSavedThereIsAMessage() async {
        let week = WeekViewModel(source: FailingSource())
        let saved = await week.createPackingList(forTrip: "Skiurlaub")
        XCTAssertFalse(saved)
        XCTAssertEqual(week.errorMessage, "Die Packliste konnte nicht angelegt werden.")
    }

    func testSavingATripDoesNotMakeAListByItself() async throws {
        let source = DemoDataSource()
        let draft = AbsenceDraft(label: "Skiurlaub", startsOn: "2026-12-20", endsOn: "2026-12-27")
        _ = await model(source).saveAbsence(draft, decisions: [:])
        let lists = try await source.loadLists()
        XCTAssertTrue(lists.isEmpty)
    }
}
