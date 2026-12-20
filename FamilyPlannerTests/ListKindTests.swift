import XCTest
@testable import FamilyPlanner

/// "Shopping list and packing list are both lists. When I create a list I say which kind, and it gets an icon."
final class ListKindTests: XCTestCase {
    func testTheKindsOnOffer() {
        XCTAssertEqual(CustomListKind.allCases, [.shopping, .packing, .tasks, .general])
    }

    func testEveryKindHasANameAndAnIconOfItsOwn() {
        let kinds = CustomListKind.allCases
        XCTAssertEqual(Set(kinds.map(\.title)).count, kinds.count)
        XCTAssertEqual(Set(kinds.map(\.systemImage)).count, kinds.count)
        XCTAssertTrue(kinds.allSatisfy { !$0.title.isEmpty && !$0.systemImage.isEmpty })
        XCTAssertEqual(CustomListKind.shopping.title, "Einkauf")
        XCTAssertEqual(CustomListKind.shopping.systemImage, "cart")
        XCTAssertEqual(CustomListKind.packing.title, "Packliste")
    }

    func testTheDatabaseWordsAreStableAndAnUnknownOneIsAnOrdinaryList() {
        for kind in CustomListKind.allCases {
            XCTAssertEqual(CustomListKind(databaseValue: kind.databaseValue), kind)
        }
        XCTAssertEqual(CustomListKind(databaseValue: "shopping"), .shopping)
        XCTAssertEqual(CustomListKind(databaseValue: "something-new"), .general)
        XCTAssertEqual(CustomListKind(databaseValue: nil), .general)
    }

    func testOnlyShoppingListsKnowTheGroupsOfTheSupermarket() {
        XCTAssertEqual(
            CustomListKind.shopping.suggestedSections,
            ["Obst & Gemüse", "Backen", "Haushalt", "Sonstiges"]
        )
        for kind in [CustomListKind.packing, .tasks, .general] {
            XCTAssertTrue(kind.suggestedSections.isEmpty)
        }
    }

    func testOnlyShoppingListsPutThingsInABasket() {
        XCTAssertEqual(CustomListKind.shopping.doneWord, "im Korb")
        XCTAssertEqual(CustomListKind.packing.doneWord, "erledigt")
    }

    func testAListWithoutKindIsAnOrdinaryList() {
        XCTAssertEqual(CustomList(id: "a", name: "Alt").kind, .general)
    }
}

@MainActor
final class CreateListWithKindTests: XCTestCase {
    func testANewListKeepsTheKindThatWasChosen() async throws {
        let source = DemoDataSource()
        let model = ListsViewModel(source: source)
        let made = await model.create(name: "Wocheneinkauf", kind: .shopping)
        XCTAssertEqual(made?.kind, .shopping)
        await model.load()
        XCTAssertEqual(model.lists.first?.kind, .shopping)
    }

    func testWithoutAChoiceItIsAnOrdinaryList() async {
        let model = ListsViewModel(source: DemoDataSource())
        let made = await model.create(name: "Irgendwas")
        XCTAssertEqual(made?.kind, .general)
    }

    func testAPackingListForATripIsOfTheKindPacking() async throws {
        let source = DemoDataSource()
        _ = await WeekViewModel(source: source).createPackingList(forTrip: "Ostsee")
        let lists = try await source.loadLists()
        XCTAssertEqual(lists.first { $0.name == "Packliste Ostsee" }?.kind, .packing)
    }

    func testACopyHasTheKindOfTheTemplate() async throws {
        let model = ListsViewModel(source: DemoDataSource())
        let template = await model.create(name: "Baumarkt", kind: .shopping)
        let copy = await model.duplicate(try XCTUnwrap(template), as: "Baumarkt 2")
        XCTAssertEqual(copy?.kind, .shopping)
    }

    func testTheProgressOfAShoppingListTalksAboutTheBasket() {
        let items = [CustomListItem(id: "a", name: "Milch", isDone: true), CustomListItem(id: "b", name: "Brot")]
        XCTAssertEqual(CustomListContent(items: items).progressText, "1 von 2 erledigt")
        XCTAssertEqual(CustomListContent(items: items).progressText(for: .shopping), "1 von 2 im Korb")
        XCTAssertNil(CustomListContent(items: []).progressText(for: .shopping))
    }
}
