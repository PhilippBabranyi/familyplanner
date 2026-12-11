import Foundation

enum ShoppingGroup: String, CaseIterable {
    case produce = "Obst & Gemüse"
    case baking = "Backen"
    case household = "Haushalt"
    case other = "Sonstiges"
}

struct ShoppingItem: Identifiable {
    let id: String
    var name: String
    var quantity: String = ""
    var group: ShoppingGroup
    var isInBasket = false
    /// Optional context, e.g. the occasion the item is for.
    var label: String?
}

/// What the shopping form delivers for an item.
struct ShoppingItemDraft: Equatable {
    var name: String
    var quantity: String
    var group: ShoppingGroup

    init(name: String = "", quantity: String = "", group: ShoppingGroup = .other) {
        self.name = name
        self.quantity = quantity
        self.group = group
    }

    init(_ item: ShoppingItem) {
        self.init(name: item.name, quantity: item.quantity, group: item.group)
    }

    /// The same with surrounding blanks removed; the name must not be empty.
    var cleaned: ShoppingItemDraft? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return ShoppingItemDraft(
            name: trimmed, quantity: quantity.trimmingCharacters(in: .whitespacesAndNewlines), group: group
        )
    }
}

struct ShoppingList {
    struct Section: Identifiable {
        let title: String
        let items: [ShoppingItem]

        var id: String { title }
    }

    static let basketTitle = "Im Korb"

    var items: [ShoppingItem]

    /// Open items grouped by category (in a fixed order), followed by everything already in the basket.
    var sections: [Section] {
        var result: [Section] = []
        for group in ShoppingGroup.allCases {
            let open = items.filter { $0.group == group && !$0.isInBasket }
            if !open.isEmpty {
                result.append(Section(title: group.rawValue, items: open))
            }
        }
        let basket = items.filter(\.isInBasket)
        if !basket.isEmpty {
            result.append(Section(title: Self.basketTitle, items: basket))
        }
        return result
    }

    var inBasketCount: Int {
        items.filter(\.isInBasket).count
    }

    mutating func toggle(_ id: String) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isInBasket.toggle()
    }

    /// Adds an item to "Sonstiges". Blank names are rejected and return false.
    @discardableResult
    mutating func add(name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        items.append(ShoppingItem(id: UUID().uuidString, name: trimmed, group: .other))
        return true
    }

    /// Changes name, amount and category of an item; the basket state stays.
    mutating func apply(_ draft: ShoppingItemDraft, to id: String) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].name = draft.name
        items[index].quantity = draft.quantity
        items[index].group = draft.group
    }

    mutating func remove(_ id: String) {
        items.removeAll { $0.id == id }
    }
}
