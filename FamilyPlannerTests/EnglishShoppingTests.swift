import XCTest
@testable import FamilyPlanner

private struct AmountCase {
    let text: String
    let name: String
    let quantity: String

    init(_ text: String, _ name: String, _ quantity: String) {
        self.text = text
        self.name = name
        self.quantity = quantity
    }
}

/// "Somebody uses the app in English: the shopping list looks English, and what he types or dictates in English
/// lands under the right heading."
final class EnglishShoppingTests: XCTestCase {
    override func tearDown() {
        LanguageManager.shared.language = .de
        super.tearDown()
    }

    // MARK: Headings are shown in the language, the stored key stays German

    func testHeadingsAreShownInEnglishAndStayGermanInGerman() {
        XCTAssertEqual(ListHeading.display("Obst & Gemüse", language: .en), "Fruit & Vegetables")
        XCTAssertEqual(ListHeading.display("Milch & Kühlregal", language: .en), "Dairy & Chilled")
        XCTAssertEqual(ListHeading.display(CustomListContent.generalTitle, language: .en), "General")
        XCTAssertEqual(ListHeading.display("Obst & Gemüse", language: .de), "Obst & Gemüse")
    }

    func testEveryGroupOfTheAppAndOfTheSortingHasAnEnglishName() {
        for group in ShoppingGroup.allCases {
            XCTAssertNotNil(ListHeading.english[group.rawValue], "\(group.rawValue) has no English name")
        }
        let sorted = ["Brot & Backwaren", "Milch & Kühlregal", "Fleisch & Fisch", "Tiefkühl", "Konserven & Vorrat",
                      "Gewürze & Öle", "Getränke", "Kleidung", "Hygiene", "Technik", "Dokumente"]
        for heading in sorted { XCTAssertNotNil(ListHeading.english[heading], "\(heading) has no English name") }
    }

    func testAHeadingSomebodyTypedStaysAsTyped() {
        XCTAssertEqual(ListHeading.display("Bei Oma", language: .en), "Bei Oma")
        XCTAssertEqual(ListHeading.display("Party", language: .en), "Party")
    }

    func testTheStoredHeadingIsNeverTheEnglishOne() {
        LanguageManager.shared.language = .en
        XCTAssertEqual(CustomListKind.shopping.defaultSection(for: "milk bananas"), "Obst & Gemüse")
        XCTAssertEqual(CustomListKind.shopping.suggestedSections, ShoppingGroup.allCases.map(\.rawValue))
    }

    func testTheBottomOfTheListAndTheProgressAreEnglish() {
        LanguageManager.shared.language = .en
        XCTAssertEqual(CustomListKind.shopping.doneTitle, "In the basket")
        XCTAssertEqual(CustomListKind.packing.doneTitle, "Done")
        let items = [
            CustomListItem(id: "1", name: "Milk", quantity: "", note: "", section: "", isDone: true),
            CustomListItem(id: "2", name: "Eggs", quantity: "", note: "", section: "", isDone: false)
        ]
        XCTAssertEqual(CustomListContent(items: items).progressText(for: .shopping), "1 of 2 in the basket")
        XCTAssertEqual(CustomListContent(items: items).progressText, "1 of 2 done")
    }

    // MARK: English names land in the right group

    func testEnglishItemsGoToTheRightGroup() {
        let expected: [(String, ShoppingGroup)] = [
            ("Bananas", .produce), ("2 tomatoes", .produce), ("strawberries", .produce), ("Red pepper", .produce),
            ("fresh basil", .produce), ("Potatoes", .produce), ("Cherries", .produce), ("lettuce", .produce),
            ("Flour", .baking), ("brown sugar", .baking), ("Baking powder", .baking), ("Dark chocolate", .baking),
            ("Walnuts", .baking), ("Baking paper", .baking), ("Vanilla extract", .baking),
            ("Toilet paper", .household), ("Dish soap", .household), ("Bin bags", .household),
            ("Toothpaste", .household), ("Batteries", .household), ("Aluminium foil", .household),
            ("Milk", .other), ("Eggs", .other), ("Black pepper", .other), ("Minute steak", .other),
            ("Salt", .other), ("Olive oil", .other)
        ]
        for (name, group) in expected {
            XCTAssertEqual(ShoppingGroup.guess(for: name), group, name)
        }
    }

    func testEnglishWordsNeedToBeWholeWords() {
        XCTAssertEqual(ShoppingGroup.guess(for: "Minute steak"), .other, "nut is in minute")
        XCTAssertEqual(ShoppingGroup.guess(for: "Peanut butter"), .baking)
        XCTAssertEqual(ShoppingGroup.guess(for: "Cornflakes"), .other)
        XCTAssertEqual(ShoppingGroup.guess(for: "Cornflour"), .baking)
        XCTAssertEqual(ShoppingGroup.guess(for: "Toilet paper"), .household, "paper alone is not a group")
    }

    func testTheGermanWordsStillWork() {
        XCTAssertEqual(ShoppingGroup.guess(for: "Zitronensaft"), .produce)
        XCTAssertEqual(ShoppingGroup.guess(for: "Backpapier"), .baking)
        XCTAssertEqual(ShoppingGroup.guess(for: "Spülmittel"), .household)
        XCTAssertEqual(ShoppingGroup.guess(for: "Milch"), .other)
        XCTAssertEqual(ShoppingGroup.guess(for: "Minutensteak"), .other, "German words are found anywhere in a word")
    }

    // MARK: Typing and dictating amounts in English

    func testEnglishAmountsAreTakenOutOfTheName() {
        let cases: [AmountCase] = [
            AmountCase("2 packs pasta", "pasta", "2 packs"), AmountCase("3 cans tomatoes", "tomatoes", "3 cans"),
            AmountCase("1 lb minced beef", "minced beef", "1 lb"), AmountCase("Eggs 12 pcs", "Eggs", "12 pcs"),
            AmountCase("2 bottles of water", "water", "2 bottles"), AmountCase("1 bunch parsley", "parsley", "1 bunch"),
            AmountCase("500 g flour", "flour", "500 g"), AmountCase("2 loaves bread", "bread", "2 loaves"),
            AmountCase("Lettuce 1 head", "Lettuce", "1 head"), AmountCase("6x Yoghurt", "Yoghurt", "6x")
        ]
        for item in cases {
            let draft = QuickEntry.draft(from: item.text)
            XCTAssertEqual(draft?.name, item.name, item.text)
            XCTAssertEqual(draft?.quantity, item.quantity, item.text)
        }
    }

    func testANumberThatIsPartOfTheNameStaysThere() {
        XCTAssertEqual(QuickEntry.draft(from: "Pizza 4 cheese")?.name, "Pizza 4 cheese")
        XCTAssertEqual(QuickEntry.draft(from: "Vitamin B12")?.quantity, "")
        XCTAssertEqual(QuickEntry.draft(from: "Bag of")?.name, "Bag of", "a lone word is no amount")
    }
}

/// "A recipe for somebody with the app in English: numbers and hints read English."
final class EnglishRecipeTests: XCTestCase {
    private let pancakes = Recipe(
        title: "Pancakes", servings: 4,
        ingredients: [
            RecipeIngredient(name: "flour", amount: 250, unit: "g", group: "Backen"),
            RecipeIngredient(name: "milk", amount: 0.5, unit: "l", group: "Sonstiges"),
            RecipeIngredient(name: "eggs", amount: 3, unit: "pcs", group: "Sonstiges")
        ]
    )

    override func tearDown() {
        LanguageManager.shared.language = .de
        super.tearDown()
    }

    func testAmountsUseADecimalPointInEnglishAndACommaInGerman() {
        LanguageManager.shared.language = .en
        XCTAssertEqual(pancakes.scaled(to: 6).map(\.quantity), ["375 g", "0.75 l", "4.5 pcs"])
        LanguageManager.shared.language = .de
        XCTAssertEqual(pancakes.scaled(to: 6).map(\.quantity), ["375 g", "0,75 l", "4,5 pcs"])
    }

    func testTheGroupOfAnIngredientStaysTheGermanKey() {
        LanguageManager.shared.language = .en
        XCTAssertEqual(pancakes.scaled(to: 4).map(\.section), ["Backen", "Sonstiges", "Sonstiges"])
        XCTAssertEqual(ListHeading.display("Backen"), "Baking")
    }

    func testPiecesInEnglishAreAddedUpLikePiecesInGerman() {
        let one = RecipeMerge.parse("3 pcs")
        let two = RecipeMerge.parse("2 pieces")
        XCTAssertEqual(one?.unit, "")
        XCTAssertEqual(two?.unit, "")
    }

    func testTheHintsUnderAnIngredientAreEnglish() {
        LanguageManager.shared.language = .en
        let line = RecipeLine(id: 0, name: "flour", quantity: "250 g", section: "Backen")
        let onList = CustomListItem(id: "1", name: "Flour", quantity: "500 g", note: "", section: "Backen")
        XCTAssertEqual(RecipeMerge.hint(for: line, existing: [onList]), "already on the list: 500 g → 750 g")
        let salt = RecipeLine(id: 1, name: "salt", quantity: "", section: "Sonstiges")
        let saltOnList = CustomListItem(id: "2", name: "Salt", quantity: "", note: "", section: "")
        XCTAssertEqual(RecipeMerge.hint(for: salt, existing: [saltOnList]), "already on the list")
    }

    func testTheRecipeRequestTellsTheBackendTheLanguage() throws {
        let body = PhotoIntakeBody(jpeg: Data([1, 2, 3]), recipe: true, language: "en")
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(body)) as? [String: Any]
        XCTAssertEqual(json?["language"] as? String, "en")
        XCTAssertEqual(json?["recipe"] as? Bool, true)
        let photo = try JSONEncoder().encode(PhotoIntakeBody(jpeg: Data()))
        let plain = try JSONSerialization.jsonObject(with: photo) as? [String: Any]
        XCTAssertNil(plain?["language"], "a photo that is no recipe sends no language")
    }
}

/// "I dictate or photograph something with the app in English: the suggestion in the bell is in English."
final class EnglishBellRequestTests: XCTestCase {
    private func json(_ body: some Encodable) throws -> [String: Any]? {
        try JSONSerialization.jsonObject(with: JSONEncoder().encode(body)) as? [String: Any]
    }

    override func tearDown() {
        LanguageManager.shared.language = .de
        super.tearDown()
    }

    func testADictatedTextCarriesTheLanguageOfTheApp() throws {
        LanguageManager.shared.language = .en
        XCTAssertEqual(try json(TextIntakeBody(text: "School trip on Friday"))?["language"] as? String, "en")
        LanguageManager.shared.language = .de
        let german = try json(TextIntakeBody(text: "Ausflug am Freitag"))
        XCTAssertEqual(german?["language"] as? String, "de")
        XCTAssertEqual(german?["text"] as? String, "Ausflug am Freitag")
    }

    func testAPhotoOfADocumentCarriesTheLanguageAndIsNoRecipe() throws {
        let body = try json(PhotoIntakeBody(jpeg: Data([1]), language: "en"))
        XCTAssertEqual(body?["language"] as? String, "en")
        XCTAssertNil(body?["recipe"])
    }
}
