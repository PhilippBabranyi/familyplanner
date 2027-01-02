import Foundation

/// What happens to an ingredient of a recipe when its name is already on the shopping list:
/// the amounts are added up, or the ingredient becomes an entry of its own.
enum RecipeMerge {
    enum Action: Equatable {
        /// A new entry.
        case addNew(RecipeLine)
        /// The entry on the list gets the new amount (the sum) and a note that says what was added from where.
        case addUp(existing: CustomListItem, quantity: String, note: String)
        /// Nothing to do: it is on the list, and neither side has an amount.
        case alreadyThere(CustomListItem)
    }

    /// A number with a unit as written on the list. Pieces ("Stk", "x", nothing) have the unit "".
    struct Amount: Equatable {
        var value: Double
        var unit: String
        /// The unit as it was written, to give it back the same way.
        var written: String

        /// Kilograms and liters are counted in grams and milliliters.
        var base: (value: Double, unit: String) {
            switch unit {
            case "kg": (value * 1000, "g")
            case "l": (value * 1000, "ml")
            default: (value, unit)
            }
        }
    }

    private static let pieceWords: Set<String> = [
        "", "x", "stk", "stk.", "stück", "st", "st.", "pc", "pc.", "pcs", "pcs.", "piece", "pieces"
    ]

    static func parse(_ text: String) -> Amount? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = trimmed.prefix { $0.isNumber || $0 == "," || $0 == "." }
        guard !digits.isEmpty, let value = Double(digits.replacingOccurrences(of: ",", with: ".")) else { return nil }
        let written = trimmed.dropFirst(digits.count).trimmingCharacters(in: .whitespaces)
        let lower = written.lowercased()
        return Amount(value: value, unit: pieceWords.contains(lower) ? "" : lower, written: written)
    }

    private static func key(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// One action per line, in the same order. Entries that are bought (ticked off) are never touched: buying it
    /// again means a new entry.
    static func plan(lines: [RecipeLine], existing: [CustomListItem], recipeTitle: String) -> [Action] {
        var pool = existing
        return lines.map { line in
            let action = action(for: line, pool: pool, recipeTitle: recipeTitle)
            if case let .addUp(item, quantity, note) = action,
               let index = pool.firstIndex(where: { $0.id == item.id }) {
                pool[index].quantity = quantity
                pool[index].note = note
            }
            return action
        }
    }

    private static func action(for line: RecipeLine, pool: [CustomListItem], recipeTitle: String) -> Action {
        let open = pool.filter { !$0.isDone && key($0.name) == key(line.name) }
        for item in open {
            if let quantity = sum(item.quantity, line.quantity) {
                let added = "+\(line.quantity) \(recipeTitle)"
                let note = item.note.isEmpty ? added : "\(item.note) · \(added)"
                return .addUp(existing: item, quantity: quantity, note: note)
            }
        }
        if let same = open.first(where: { $0.quantity.isEmpty && line.quantity.isEmpty }) { return .alreadyThere(same) }
        return .addNew(line)
    }

    /// The sum in the unit of the first amount, nil if the two cannot be added.
    private static func sum(_ first: String, _ second: String) -> String? {
        guard let one = parse(first), let two = parse(second), one.base.unit == two.base.unit else { return nil }
        let factor = one.unit == "kg" || one.unit == "l" ? 1000.0 : 1
        let total = (one.base.value + two.base.value) / factor
        let unit = one.written.lowercased() == "x" ? "" : one.written
        return unit.isEmpty ? format(total) : "\(format(total)) \(unit)"
    }

    /// Up to two decimals, whole numbers from 100 on; no trailing zeros.
    private static func format(_ value: Double) -> String {
        let rounded = value >= 100 ? value.rounded() : (value * 100).rounded() / 100
        if rounded == rounded.rounded() { return String(Int(rounded)) }
        return String(rounded).replacingOccurrences(of: ".", with: RecipeQuantity.decimalSeparator)
    }

    private static var onList: String { tr("steht schon drauf", "already on the list") }

    /// What the sheet says under an ingredient before anything is changed; nil if it is not on the list.
    static func hint(for line: RecipeLine, existing: [CustomListItem]) -> String? {
        let open = existing.filter { !$0.isDone && key($0.name) == key(line.name) }
        guard let first = open.first else { return nil }
        switch action(for: line, pool: existing, recipeTitle: "") {
        case let .addUp(item, quantity, _): return "\(onList): \(item.quantity) → \(quantity)"
        case .alreadyThere: return onList
        case .addNew:
            let there = first.quantity.isEmpty ? tr("ohne Menge", "no amount") : first.quantity
            if let one = parse(first.quantity), let two = parse(line.quantity), one.base.unit != two.base.unit {
                return "\(onList): \(there) (\(tr("andere Einheit, eigener Eintrag", "other unit, own entry")))"
            }
            return "\(onList): \(there) (\(tr("eigener Eintrag", "own entry")))"
        }
    }
}
