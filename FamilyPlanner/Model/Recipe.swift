import Foundation

/// One ingredient as the AI read it from the photo, for the portions the recipe is written for.
struct RecipeIngredient: Equatable, Codable {
    var name: String
    /// Nil if the recipe gives no amount ("Salz nach Geschmack").
    var amount: Double?
    var unit: String
    /// The supermarket group; anything unknown counts as "Sonstiges".
    var group: String

    /// The heading on the shopping list.
    var section: String {
        ShoppingGroup(rawValue: group)?.rawValue ?? ShoppingGroup.other.rawValue
    }
}

struct Recipe: Equatable, Codable {
    var title: String
    /// For how many portions the recipe is written; nil if it does not say.
    var servings: Int?
    var ingredients: [RecipeIngredient]

    static let defaultPeople = 4
    static let peopleRange = 1...30

    /// What the question "for how many people?" starts with: the portions of the recipe.
    var suggestedPeople: Int { Self.clampedPeople(servings ?? Self.defaultPeople) }

    static func clampedPeople(_ people: Int) -> Int {
        min(max(people, peopleRange.lowerBound), peopleRange.upperBound)
    }

    /// The ingredients for `people` people, ready for a shopping list. A recipe without portions is not scaled.
    func scaled(to people: Int) -> [RecipeLine] {
        let factor = servings.map { Double(Self.clampedPeople(people)) / Double($0) } ?? 1
        return ingredients.enumerated().map { index, ingredient in
            RecipeLine(
                id: index, name: ingredient.name,
                quantity: RecipeQuantity.text(amount: ingredient.amount.map { $0 * factor }, unit: ingredient.unit),
                section: ingredient.section
            )
        }
    }
}

/// An ingredient with the amount for the chosen number of people.
struct RecipeLine: Identifiable, Equatable {
    let id: Int
    let name: String
    let quantity: String
    let section: String
}

/// "250 g", "1,5 EL", "3": amounts as a person writes them on a shopping list.
enum RecipeQuantity {
    static func text(amount: Double?, unit: String) -> String {
        let unit = unit.trimmingCharacters(in: .whitespaces)
        guard let amount else { return unit }
        let number = format(amount)
        return unit.isEmpty ? number : "\(number) \(unit)"
    }

    /// Whole numbers from 10 on, one decimal below 10, two decimals below 1; no trailing ",0".
    private static func format(_ amount: Double) -> String {
        let decimals = amount >= 10 ? 0 : (amount >= 1 ? 1 : 2)
        let factor = pow(10.0, Double(decimals))
        let rounded = (amount * factor).rounded() / factor
        if rounded == rounded.rounded() { return String(Int(rounded)) }
        return String(rounded).replacingOccurrences(of: ".", with: decimalSeparator)
    }

    /// "1,5" in German, "1.5" in English.
    static var decimalSeparator: String { LanguageManager.shared.language == .de ? "," : "." }
}

/// What the Edge Function `text-intake` answers to a recipe photo.
struct RecipeAnswer: Decodable {
    let recipe: Recipe?
}

extension Recipe {
    /// A small invented recipe for the demo data.
    static let demo = Recipe(
        title: "Pfannkuchen", servings: 4,
        ingredients: [
            RecipeIngredient(name: "Mehl", amount: 250, unit: "g", group: "Backen"),
            RecipeIngredient(name: "Milch", amount: 0.5, unit: "l", group: "Sonstiges"),
            RecipeIngredient(name: "Eier", amount: 3, unit: "", group: "Sonstiges")
        ]
    )
}
