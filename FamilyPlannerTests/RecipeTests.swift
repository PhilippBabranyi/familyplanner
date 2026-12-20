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
        XCTAssertEqual(result, RecipeAddResult(listName: "Einkauf", added: 4, skipped: 0))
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

    func testWhatIsAlreadyOnTheListIsNotAddedTwice() async throws {
        let demo = await source()
        let list = try await demo.createList(name: "Wocheneinkauf", kind: .shopping)
        _ = try await demo.addListItem(listId: list.id, draft: CustomListItemDraft(name: "mehl", quantity: "1 kg"))
        let model = RecipeViewModel(source: demo)
        await model.read(photo: Data([1]))
        await model.loadTargets()
        let result = await model.addToList()
        XCTAssertEqual(result, RecipeAddResult(listName: "Wocheneinkauf", added: 3, skipped: 1))
        let after = try await demo.loadListItems(listId: list.id)
        XCTAssertEqual(after.count, 4)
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

/// "Weihnachten is no shopping list, but I want the ingredients on it."
@MainActor
final class RecipeOnAnyListTests: XCTestCase {
    func testOtherListsCanBeChosenToo() async throws {
        let demo = DemoDataSource()
        await demo.setRecipeToRead(pancakes)
        let xmas = try await demo.createList(name: "Weihnachten")
        let model = RecipeViewModel(source: demo)
        await model.read(photo: Data([1]))
        await model.loadTargets()
        XCTAssertEqual(model.shoppingLists, [])
        XCTAssertEqual(model.otherLists, [xmas])
        XCTAssertEqual(model.target, .new, "without a shopping list a new one is still the first offer")
        model.target = .list(xmas)
        let result = await model.addToList()
        XCTAssertEqual(result, RecipeAddResult(listName: "Weihnachten", added: 4, skipped: 0))
        let items = try await demo.loadListItems(listId: xmas.id)
        XCTAssertEqual(items.count, 4)
        let stored = try await demo.loadLists()
        XCTAssertEqual(stored.count, 1, "no extra list was created")
    }

    func testAShoppingListStillComesFirst() async throws {
        let demo = DemoDataSource()
        _ = try await demo.createList(name: "Weihnachten")
        let groceries = try await demo.createList(name: "Wocheneinkauf", kind: .shopping)
        let model = RecipeViewModel(source: demo)
        await model.loadTargets()
        XCTAssertEqual(model.target, .list(groceries))
        XCTAssertEqual(model.otherLists.map(\.name), ["Weihnachten"])
    }
}

/// "A list that was made before the kinds existed can be given a kind afterwards."
@MainActor
final class ChangeListKindTests: XCTestCase {
    func testTheKindOfAnExistingListCanBeChanged() async throws {
        let demo = DemoDataSource()
        let model = ListsViewModel(source: demo)
        let created = await model.create(name: "Weihnachten")
        let list = try XCTUnwrap(created)
        let changed = await model.changeKind(of: list, to: .shopping)
        XCTAssertTrue(changed)
        XCTAssertEqual(model.lists.first?.kind, .shopping)
        let stored = try await demo.loadLists()
        XCTAssertEqual(stored.first?.kind, .shopping)
        XCTAssertEqual(stored.first?.name, "Weihnachten")
    }

    func testAFailingChangeKeepsTheOldKindAndSaysSo() async throws {
        let model = ListsViewModel(source: ReadOnlySource())
        await model.load()
        let list = CustomList(id: "x", name: "Alt")
        let changed = await model.changeKind(of: list, to: .packing)
        XCTAssertFalse(changed)
        XCTAssertEqual(model.errorMessage, "Die Art der Liste konnte nicht geändert werden.")
    }
}
