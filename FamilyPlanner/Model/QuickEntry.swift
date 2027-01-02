import Foundation

/// What is typed into the field at the bottom of a list, for example "500 g Tomaten" or "Eier 6x".
enum QuickEntry {
    /// Words after a number that make it an amount. A number without one of them belongs to the name ("Pizza 4 Käse").
    private static let units: Set<String> = [
        "x", "×", "g", "kg", "ml", "cl", "l", "stück", "stk", "stk.", "pck", "pck.", "packung", "packungen", "dose",
        "dosen", "flasche", "flaschen", "bund", "glas", "gläser", "becher", "tüte", "tüten", "kasten", "kästen",
        // English
        "lb", "lbs", "oz", "pc", "pcs", "piece", "pieces", "pack", "packs", "packet", "packets", "pkg", "can", "cans",
        "tin", "tins", "bottle", "bottles", "bunch", "bunches", "jar", "jars", "bag", "bags", "box", "boxes",
        "carton", "cartons", "dozen", "tbsp", "tsp", "cup", "cups", "loaf", "loaves", "head", "heads", "pint", "pints"
    ]

    /// The entry for a line of text. The amount may stand in front of the name or behind it. Nil for an empty line.
    static func draft(from text: String) -> CustomListItemDraft? {
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return nil }
        let whole = CustomListItemDraft(name: words.joined(separator: " "))
        // One word ("500g") or two ("500 g") at the beginning, then at the end.
        for length in [1, 2] where words.count > length {
            let front = Array(words.prefix(length))
            if isAmount(front) { return draft(name: words.dropFirst(length), amount: front) }
        }
        for length in [1, 2] where words.count > length {
            let back = Array(words.suffix(length))
            if isAmount(back) { return draft(name: words.dropLast(length), amount: back) }
        }
        return whole
    }

    private static func draft(name: ArraySlice<String>, amount: [String]) -> CustomListItemDraft {
        // "2 bottles of water": the "of" belongs to the amount.
        let rest = name.first?.lowercased() == "of" && name.count > 1 ? name.dropFirst() : name
        return CustomListItemDraft(name: rest.joined(separator: " "), quantity: amount.joined(separator: " "))
    }

    private static func isAmount(_ words: [String]) -> Bool {
        if words.count == 2 { return isNumber(words[0]) && units.contains(words[1].lowercased()) }
        guard let word = words.first else { return false }
        let number = word.prefix { !$0.isLetter && $0 != "×" }
        let unit = word.dropFirst(number.count).lowercased()
        return isNumber(String(number)) && units.contains(unit)
    }

    /// "3", "1,5", "1/2" or "½".
    private static func isNumber(_ text: String) -> Bool {
        text.contains(where: \.isNumber) && text.allSatisfy { $0.isNumber || ",./-".contains($0) }
    }
}
