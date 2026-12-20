import XCTest
@testable import FamilyPlanner

private let pancakes = Recipe(
    title: "Pfannkuchen", servings: 4,
    ingredients: [
        RecipeIngredient(name: "Mehl", amount: 250, unit: "g", group: "Backen"),
        RecipeIngredient(name: "Milch", amount: 0.5, unit: "l", group: "Sonstiges"),
        RecipeIngredient(name: "Eier", amount: 3, unit: "", group: "Sonstiges"),
        RecipeIngredient(name: "Salz", amount: nil, unit: "", group: "Sonstiges")
    ]
)

private func item(_ name: String, _ quantity: String = "", note: String = "", done: Bool = false) -> CustomListItem {
    CustomListItem(id: "id-\(name)-\(quantity)", name: name, quantity: quantity, note: note, isDone: done)
}

private func line(_ name: String, _ quantity: String, id: Int = 0) -> RecipeLine {
    RecipeLine(id: id, name: name, quantity: quantity, section: "Sonstiges")
}

/// "Rotkohl is on the list with 1 Stk and the recipe needs 1 Stk more: then 2 Stk are to be bought."
final class RecipeMergeTests: XCTestCase {
    private func plan(
        _ lines: [RecipeLine], _ existing: [CustomListItem], title: String = "Gans"
    ) -> [RecipeMerge.Action] {
        RecipeMerge.plan(lines: lines, existing: existing, recipeTitle: title)
    }

    func testAmountsAreReadTheWayPeopleWriteThem() {
        XCTAssertEqual(RecipeMerge.parse("500 g")?.value, 500)
        XCTAssertEqual(RecipeMerge.parse("1,5 l")?.value, 1.5)
        XCTAssertEqual(RecipeMerge.parse("1.5")?.value, 1.5)
        XCTAssertEqual(RecipeMerge.parse("3x")?.unit, "")
        XCTAssertEqual(RecipeMerge.parse("4 Stk")?.unit, "")
        XCTAssertEqual(RecipeMerge.parse("2 EL")?.unit, "el")
        XCTAssertNil(RecipeMerge.parse(""))
        XCTAssertNil(RecipeMerge.parse("eine Packung"))
    }

    func testTheSameUnitIsAddedUpAndNamedInTheNote() {
        let actions = plan([line("Rotkohl", "1 Stk")], [item("Rotkohl", "1 Stk")])
        XCTAssertEqual(actions.count, 1)
        guard case let .addUp(existing, quantity, note) = actions[0] else { return XCTFail("expected addUp") }
        XCTAssertEqual(existing.name, "Rotkohl")
        XCTAssertEqual(quantity, "2 Stk")
        XCTAssertEqual(note, "+1 Stk Gans")
    }

    func testTheNoteKeepsWhatWasThereAndGrowsWithEveryRecipe() {
        let actions = plan([line("Mehl", "250 g")], [item("Mehl", "500 g", note: "+500 g Brot")], title: "Kuchen")
        guard case let .addUp(_, quantity, note) = actions[0] else { return XCTFail("expected addUp") }
        XCTAssertEqual(quantity, "750 g")
        XCTAssertEqual(note, "+500 g Brot · +250 g Kuchen")
    }

    func testKilogramsAndGramsLitersAndMillilitersBelongTogether() {
        guard case let .addUp(_, kilos, _) = plan([line("Mehl", "250 g")], [item("Mehl", "1 kg")])[0],
              case let .addUp(_, grams, _) = plan([line("Mehl", "1 kg")], [item("Mehl", "500 g")])[0],
              case let .addUp(_, liters, _) = plan([line("Milch", "250 ml")], [item("Milch", "1 l")])[0]
        else { return XCTFail("expected addUp") }
        XCTAssertEqual(kilos, "1,25 kg")
        XCTAssertEqual(grams, "1500 g")
        XCTAssertEqual(liters, "1,25 l")
    }

    func testPiecesWithAndWithoutAWordAreTheSame() {
        guard case let .addUp(_, quantity, _) = plan([line("Eier", "3")], [item("Eier", "6x")])[0] else {
            return XCTFail("expected addUp")
        }
        XCTAssertEqual(quantity, "9")
    }

    func testOtherUnitsStayAsAnEntryOfTheirOwn() {
        let actions = plan([line("Zucker", "2 EL")], [item("Zucker", "500 g")])
        XCTAssertEqual(actions, [.addNew(line("Zucker", "2 EL"))])
    }

    func testWhenTheListHasNoNumberTheNewAmountIsAnEntryOfItsOwn() {
        XCTAssertEqual(plan([line("Mehl", "250 g")], [item("Mehl")]), [.addNew(line("Mehl", "250 g"))])
        XCTAssertEqual(
            plan([line("Mehl", "250 g")], [item("Mehl", "eine Packung")]), [.addNew(line("Mehl", "250 g"))]
        )
    }

    func testWithoutAnAmountOnBothSidesThereIsNothingToAdd() {
        let existing = item("Salz")
        XCTAssertEqual(plan([line("Salz", "")], [existing]), [.alreadyThere(existing)])
    }

    func testAnIngredientWithoutAmountNextToAnAmountIsAnEntryOfItsOwn() {
        XCTAssertEqual(plan([line("Salz", "")], [item("Salz", "1 Pck")]), [.addNew(line("Salz", ""))])
    }

    func testWhatIsAlreadyInTheBasketIsBoughtAgain() {
        let bought = item("Rotkohl", "1 Stk", done: true)
        XCTAssertEqual(plan([line("Rotkohl", "1 Stk")], [bought]), [.addNew(line("Rotkohl", "1 Stk"))])
    }

    func testAnOpenEntryIsUsedEvenWhenABoughtOneComesFirst() {
        let bought = item("Rotkohl", "2 Stk", done: true)
        let open = item("Rotkohl", "1 Stk")
        guard case let .addUp(existing, quantity, _) = plan([line("Rotkohl", "1 Stk")], [bought, open])[0] else {
            return XCTFail("expected addUp")
        }
        XCTAssertEqual(existing, open)
        XCTAssertEqual(quantity, "2 Stk")
    }

    func testNamesAreComparedWithoutCaseAndBlanks() {
        guard case .addUp = plan([line(" rotkohl ", "1 Stk")], [item("Rotkohl", "1 Stk")])[0] else {
            return XCTFail("expected addUp")
        }
    }

    func testSumsKeepTheirDecimals() {
        guard case let .addUp(_, quantity, _) = plan([line("Zimt", "0,25 TL")], [item("Zimt", "1,5 TL")])[0] else {
            return XCTFail("expected addUp")
        }
        XCTAssertEqual(quantity, "1,75 TL")
    }

    func testTheHintTellsWhatHappens() {
        func hint(_ new: RecipeLine, _ existing: [CustomListItem]) -> String? {
            RecipeMerge.hint(for: new, existing: existing)
        }
        XCTAssertEqual(hint(line("Mehl", "250 g"), [item("Mehl", "500 g")]), "steht schon drauf: 500 g → 750 g")
        XCTAssertEqual(hint(line("Salz", ""), [item("Salz")]), "steht schon drauf")
        XCTAssertEqual(
            hint(line("Zucker", "2 EL"), [item("Zucker", "500 g")]),
            "steht schon drauf: 500 g (andere Einheit, eigener Eintrag)"
        )
        XCTAssertEqual(hint(line("Salz", ""), [item("Salz", "1 Pck")]), "steht schon drauf: 1 Pck (eigener Eintrag)")
        XCTAssertNil(hint(line("Rotkohl", "1 Stk"), [item("Rotkohl", "1 Stk", done: true)]))
        XCTAssertNil(hint(line("Speck", "4 Stk"), [item("Rotkohl", "1 Stk")]))
    }
}

@MainActor
final class RecipeMergeFlowTests: XCTestCase {
    func testThePreviewShowsWhatWillBeAddedUpBeforeAnythingHappens() async throws {
        let demo = DemoDataSource()
        await demo.setRecipeToRead(pancakes)
        let list = try await demo.createList(name: "Wocheneinkauf", kind: .shopping)
        _ = try await demo.addListItem(listId: list.id, draft: CustomListItemDraft(name: "Mehl", quantity: "500 g"))
        let model = RecipeViewModel(source: demo)
        await model.read(photo: Data([1]))
        await model.loadTargets()
        XCTAssertEqual(model.items.first { $0.name == "Mehl" }?.hint, "steht schon drauf: 500 g → 750 g")
        XCTAssertNil(model.items.first { $0.name == "Eier" }?.hint)
        model.setPeople(8)
        XCTAssertEqual(model.items.first { $0.name == "Mehl" }?.hint, "steht schon drauf: 500 g → 1000 g")
        let stored = try await demo.loadListItems(listId: list.id)
        XCTAssertEqual(stored.first?.quantity, "500 g", "looking does not change anything")
    }

    func testThePreviewFollowsTheChosenList() async throws {
        let demo = DemoDataSource()
        await demo.setRecipeToRead(pancakes)
        let first = try await demo.createList(name: "Eins", kind: .shopping)
        let second = try await demo.createList(name: "Zwei", kind: .shopping)
        _ = try await demo.addListItem(listId: second.id, draft: CustomListItemDraft(name: "Mehl", quantity: "1 kg"))
        let model = RecipeViewModel(source: demo)
        await model.read(photo: Data([1]))
        await model.loadTargets()
        XCTAssertEqual(model.target, .list(first))
        XCTAssertNil(model.items.first { $0.name == "Mehl" }?.hint)
        model.target = .list(second)
        await model.refreshExisting()
        XCTAssertEqual(model.items.first { $0.name == "Mehl" }?.hint, "steht schon drauf: 1 kg → 1,25 kg")
        model.target = .new
        await model.refreshExisting()
        XCTAssertNil(model.items.first { $0.name == "Mehl" }?.hint)
    }

    func testTheConfirmationSaysWhereAmountsWereAddedUp() {
        let result = RecipeAddResult(listName: "Einkauf", added: 3, merged: 1, skipped: 0)
        XCTAssertEqual(
            RecipeViewModel.confirmationText(result),
            "3 Zutaten stehen auf der Liste „Einkauf“. Bei 1 wurde die Menge ergänzt."
        )
        let several = RecipeAddResult(listName: "Einkauf", added: 1, merged: 2, skipped: 1)
        XCTAssertEqual(
            RecipeViewModel.confirmationText(several),
            "1 Zutat steht auf der Liste „Einkauf“. Bei 2 wurde die Menge ergänzt. 1 war schon drauf."
        )
    }

    func testTwoRecipesInARowAddUp() async throws {
        let demo = DemoDataSource()
        await demo.setRecipeToRead(pancakes)
        let list = try await demo.createList(name: "Wocheneinkauf", kind: .shopping)
        for _ in 1...2 {
            let model = RecipeViewModel(source: demo)
            await model.read(photo: Data([1]))
            await model.loadTargets()
            _ = await model.addToList()
        }
        let items = try await demo.loadListItems(listId: list.id)
        XCTAssertEqual(items.count, 4, "Salz has no amount and stays once")
        XCTAssertEqual(items.first { $0.name == "Mehl" }?.quantity, "500 g")
        XCTAssertEqual(items.first { $0.name == "Eier" }?.quantity, "6")
    }
}
