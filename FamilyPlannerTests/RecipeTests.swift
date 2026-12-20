import XCTest
@testable import FamilyPlanner

private func ingredient(
    _ name: String, _ amount: Double?, _ unit: String = "", group: String = "Sonstiges"
) -> RecipeIngredient {
    RecipeIngredient(name: name, amount: amount, unit: unit, group: group)
}

private let pancakes = Recipe(
    title: "Pfannkuchen", servings: 4,
    ingredients: [
        ingredient("Mehl", 250, "g", group: "Backen"),
        ingredient("Milch", 0.5, "l"),
        ingredient("Eier", 3),
        ingredient("Salz", nil)
    ]
)

/// "I photograph a recipe, say for how many people, and the amounts on my shopping list are right."
final class RecipeScalingTests: XCTestCase {
    func testTheAmountsStayTheSameForTheOriginalNumberOfPeople() {
        let items = pancakes.scaled(to: 4)
        XCTAssertEqual(items.map(\.quantity), ["250 g", "0,5 l", "3", ""])
    }

    func testTheAmountsGrowWithMorePeople() {
        let items = pancakes.scaled(to: 6)
        XCTAssertEqual(items.map(\.quantity), ["375 g", "0,75 l", "4,5", ""])
    }

    func testTheAmountsShrinkWithFewerPeople() {
        let items = pancakes.scaled(to: 2)
        XCTAssertEqual(items.map(\.quantity), ["125 g", "0,25 l", "1,5", ""])
    }

    func testBigAmountsAreRoundedToWholeNumbers() {
        let rice = Recipe(title: "Reis", servings: 4, ingredients: [ingredient("Reis", 333, "g")])
        XCTAssertEqual(rice.scaled(to: 5).first?.quantity, "416 g")
        let flour = Recipe(title: "Brot", servings: 3, ingredients: [ingredient("Mehl", 500, "g")])
        XCTAssertEqual(flour.scaled(to: 4).first?.quantity, "667 g")
    }

    func testAmountsBelowTenKeepOneDecimalAndSmallOnesTwo() {
        let recipe = Recipe(title: "x", servings: 4, ingredients: [
            ingredient("Zucker", 7, "EL"), ingredient("Zimt", 0.25, "TL")
        ])
        XCTAssertEqual(recipe.scaled(to: 3).map(\.quantity), ["5,3 EL", "0,19 TL"])
    }

    func testIngredientsWithoutAmountKeepTheirUnitOrNothing() {
        let recipe = Recipe(title: "x", servings: 2, ingredients: [ingredient("Pfeffer", nil, "Prise")])
        XCTAssertEqual(recipe.scaled(to: 8).first?.quantity, "Prise")
    }

    func testWithoutPortionsInTheRecipeNothingIsScaled() {
        let recipe = Recipe(title: "x", servings: nil, ingredients: [ingredient("Mehl", 100, "g")])
        XCTAssertEqual(recipe.scaled(to: 10).first?.quantity, "100 g")
        XCTAssertEqual(recipe.suggestedPeople, 4)
        XCTAssertEqual(pancakes.suggestedPeople, 4)
        XCTAssertEqual(Recipe(title: "y", servings: 6, ingredients: []).suggestedPeople, 6)
    }

    func testTheGroupDecidesTheHeadingOnTheList() {
        XCTAssertEqual(pancakes.scaled(to: 4).map(\.section), ["Backen", "Sonstiges", "Sonstiges", "Sonstiges"])
        XCTAssertEqual(ingredient("X", 1, group: "Gewürze").section, "Sonstiges")
    }

    func testTheNumberOfPeopleIsKeptInASensibleRange() {
        XCTAssertEqual(Recipe.clampedPeople(0), 1)
        XCTAssertEqual(Recipe.clampedPeople(-4), 1)
        XCTAssertEqual(Recipe.clampedPeople(8), 8)
        XCTAssertEqual(Recipe.clampedPeople(500), 30)
    }

    func testTheAnswerOfTheServerIsUnderstood() throws {
        let json = """
        {"recipe":{"title":"Pfannkuchen","servings":4,"ingredients":[
          {"name":"Mehl","amount":250,"unit":"g","group":"Backen"},
          {"name":"Salz","amount":null,"unit":"","group":"Sonstiges"}]}}
        """
        let answer = try JSONDecoder().decode(RecipeAnswer.self, from: Data(json.utf8))
        XCTAssertEqual(answer.recipe?.ingredients.count, 2)
        XCTAssertNil(answer.recipe?.ingredients.last?.amount)
        let none = try JSONDecoder().decode(RecipeAnswer.self, from: Data(#"{"recipe":null}"#.utf8))
        XCTAssertNil(none.recipe)
    }
}

@MainActor
final class RecipeFlowTests: XCTestCase {
    private func source(recipe: Recipe? = pancakes) async -> DemoDataSource {
        let source = DemoDataSource()
        await source.setRecipeToRead(recipe)
        return source
    }

    func testAReadRecipeStartsWithItsOwnPortionsAndEverythingSelected() async {
        let model = RecipeViewModel(source: await source())
        await model.read(photo: Data([1, 2, 3]))
        XCTAssertEqual(model.recipe, pancakes)
        XCTAssertEqual(model.people, 4)
        XCTAssertEqual(model.items.count, 4)
        XCTAssertTrue(model.items.allSatisfy(\.isSelected))
    }

    func testChangingThePeopleChangesTheAmounts() async {
        let model = RecipeViewModel(source: await source())
        await model.read(photo: Data([1]))
        model.setPeople(8)
        XCTAssertEqual(model.items.map(\.quantity), ["500 g", "1 l", "6", ""])
        model.setPeople(0)
        XCTAssertEqual(model.people, 1)
    }

    func testAPhotoWithoutRecipeSaysSo() async {
        let model = RecipeViewModel(source: await source(recipe: nil))
        await model.read(photo: Data([1]))
        XCTAssertNil(model.recipe)
        XCTAssertEqual(model.message, "Auf dem Foto habe ich kein Rezept mit Zutaten gefunden.")
        XCTAssertFalse(model.isReading)
    }

    func testAPhotoThatCannotBeReadAsksForAnotherOne() async {
        let model = RecipeViewModel(source: await source())
        await model.read(photo: nil)
        XCTAssertNil(model.recipe)
        XCTAssertEqual(model.message, "Das Foto konnte nicht gelesen werden. Bitte ein anderes versuchen.")
    }

    func testWhenTheServerFailsThereIsAFriendlyMessage() async {
        let demo = await source()
        await demo.setRecipeFails(true)
        let model = RecipeViewModel(source: demo)
        await model.read(photo: Data([1]))
        XCTAssertNil(model.recipe)
        XCTAssertEqual(model.message, "Das hat nicht geklappt. Bitte gleich noch einmal versuchen.")
    }

    func testWithoutAShoppingListANewOneIsOffered() async {
        let model = RecipeViewModel(source: await source())
        await model.loadTargets()
        XCTAssertEqual(model.target, .new)
        XCTAssertEqual(model.newListName, "Einkauf")
    }

    func testAShoppingListIsPreselectedAndOtherKindsAreNotOffered() async throws {
        let demo = await source()
        _ = try await demo.createList(name: "Packliste", kind: .packing)
        let groceries = try await demo.createList(name: "Wocheneinkauf", kind: .shopping)
        let model = RecipeViewModel(source: demo)
        await model.loadTargets()
        XCTAssertEqual(model.shoppingLists.map(\.name), ["Wocheneinkauf"])
        XCTAssertEqual(model.target, .list(groceries))
    }

    func testAddingToANewListCreatesAShoppingList() async throws {
        let demo = await source()
        let model = RecipeViewModel(source: demo)
        await model.read(photo: Data([1]))
        await model.loadTargets()
        model.setPeople(2)
        let result = await model.addToList()
        XCTAssertEqual(result, RecipeAddResult(listName: "Einkauf", added: 4, merged: 0, skipped: 0))
        let lists = try await demo.loadLists()
        XCTAssertEqual(lists.map(\.name), ["Einkauf"])
        XCTAssertEqual(lists.first?.kind, .shopping)
        let items = try await demo.loadListItems(listId: try XCTUnwrap(lists.first?.id))
        XCTAssertEqual(items.map(\.name), ["Mehl", "Milch", "Eier", "Salz"])
        XCTAssertEqual(items.map(\.quantity), ["125 g", "0,25 l", "1,5", ""])
        XCTAssertEqual(items.map(\.section), ["Backen", "Sonstiges", "Sonstiges", "Sonstiges"])
        XCTAssertTrue(items.allSatisfy { $0.note == "Pfannkuchen" })
    }

    func testAddingToAnExistingListKeepsWhatIsThere() async throws {
        let demo = await source()
        let list = try await demo.createList(name: "Wocheneinkauf", kind: .shopping)
        _ = try await demo.addListItem(listId: list.id, draft: CustomListItemDraft(name: "Butter"))
        let model = RecipeViewModel(source: demo)
        await model.read(photo: Data([1]))
        await model.loadTargets()
        let result = await model.addToList()
        XCTAssertEqual(result?.added, 4)
        let items = try await demo.loadListItems(listId: list.id)
        XCTAssertEqual(items.count, 5)
        XCTAssertEqual(items.first?.name, "Butter")
        let lists = try await demo.loadLists()
        XCTAssertEqual(lists.count, 1)
    }

    func testWhatIsNotWantedStaysOff() async throws {
        let demo = await source()
        let model = RecipeViewModel(source: demo)
        await model.read(photo: Data([1]))
        await model.loadTargets()
        model.toggle(try XCTUnwrap(model.items.first { $0.name == "Salz" }).id)
        model.toggle(try XCTUnwrap(model.items.first { $0.name == "Eier" }).id)
        let result = await model.addToList()
        XCTAssertEqual(result?.added, 2)
        let lists = try await demo.loadLists()
        let items = try await demo.loadListItems(listId: try XCTUnwrap(lists.first?.id))
        XCTAssertEqual(items.map(\.name), ["Mehl", "Milch"])
    }

    func testWhatIsAlreadyOnTheListGetsTheAmountAddedUp() async throws {
        let demo = await source()
        let list = try await demo.createList(name: "Wocheneinkauf", kind: .shopping)
        _ = try await demo.addListItem(listId: list.id, draft: CustomListItemDraft(name: "mehl", quantity: "1 kg"))
        let model = RecipeViewModel(source: demo)
        await model.read(photo: Data([1]))
        await model.loadTargets()
        let result = await model.addToList()
        XCTAssertEqual(result, RecipeAddResult(listName: "Wocheneinkauf", added: 3, merged: 1, skipped: 0))
        let after = try await demo.loadListItems(listId: list.id)
        XCTAssertEqual(after.count, 4)
        let flour = try XCTUnwrap(after.first { $0.name == "mehl" })
        XCTAssertEqual(flour.quantity, "1,25 kg")
        XCTAssertEqual(flour.note, "+250 g Pfannkuchen")
    }

    func testAFinishedItemOnTheListDoesNotBlockANewOne() async throws {
        let demo = await source()
        let list = try await demo.createList(name: "Wocheneinkauf", kind: .shopping)
        let old = try await demo.addListItem(listId: list.id, draft: CustomListItemDraft(name: "Mehl"))
        try await demo.setListItemDone(id: old.id, done: true)
        let model = RecipeViewModel(source: demo)
        await model.read(photo: Data([1]))
        await model.loadTargets()
        let result = await model.addToList()
        XCTAssertEqual(result?.added, 4)
    }

    func testNothingSelectedAddsNothingAndCreatesNoList() async throws {
        let demo = await source()
        let model = RecipeViewModel(source: demo)
        await model.read(photo: Data([1]))
        await model.loadTargets()
        for item in model.items { model.toggle(item.id) }
        XCTAssertFalse(model.canAdd)
        let result = await model.addToList()
        XCTAssertNil(result)
        let lists = try await demo.loadLists()
        XCTAssertTrue(lists.isEmpty)
    }

    func testABlankNameForTheNewListFallsBackToEinkauf() async throws {
        let demo = await source()
        let model = RecipeViewModel(source: demo)
        await model.read(photo: Data([1]))
        await model.loadTargets()
        model.newListName = "   "
        let result = await model.addToList()
        XCTAssertEqual(result?.listName, "Einkauf")
    }

    func testAfterAddingTheSheetCanBeClosedAndTheRecipeIsDone() async {
        let model = RecipeViewModel(source: await source())
        await model.read(photo: Data([1]))
        await model.loadTargets()
        _ = await model.addToList()
        XCTAssertEqual(model.confirmation, "4 Zutaten stehen auf der Liste „Einkauf“.")
    }
}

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
