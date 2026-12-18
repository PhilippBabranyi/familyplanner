import Foundation

/// The shared shopping list.
@MainActor
final class ShoppingViewModel: ObservableObject {
    @Published private(set) var list = ShoppingList(items: [])
    @Published private(set) var errorMessage: String?

    private let source: FamilyDataSource
    /// Called after something was changed here (not after loading), e.g. to bring the watch up to date.
    var afterChange: (() async -> Void)?
    /// Articles that were deleted here. An answer that was asked for before the deletion must not bring them back.
    private var deletedIds: Set<String> = []

    init(source: FamilyDataSource) {
        self.source = source
    }

    func load() async {
        do {
            var loaded = try await source.loadShoppingList()
            loaded.items.removeAll { deletedIds.contains($0.id) }
            list = loaded
            errorMessage = nil
        } catch {
            // A request that was cancelled (the view went away, a newer load started) is not an error.
            if isCancellation(error) { return }
            errorMessage = MissingMigration.message("Einkaufsliste konnte nicht geladen werden.", error: error)
        }
    }

    func toggle(_ id: String) async {
        guard let item = list.items.first(where: { $0.id == id }) else { return }
        let previous = list
        list.toggle(id)
        do {
            try await source.setInBasket(id: id, inBasket: !item.isInBasket)
            errorMessage = nil
        } catch {
            list = previous
            errorMessage = "Die Änderung konnte nicht gespeichert werden."
            return
        }
        await afterChange?()
    }

    /// A tap on the watch: the item goes into the basket (and stays there if it already is). True if it is done and
    /// the request can be forgotten, false if it has to be tried again later. An item that is gone counts as done.
    func putInBasket(id: String) async -> Bool {
        if !list.items.contains(where: { $0.id == id }) { await load() }
        guard let item = list.items.first(where: { $0.id == id }) else { return errorMessage == nil }
        if item.isInBasket { return true }
        let previous = list
        list.toggle(id)
        do {
            try await source.setInBasket(id: id, inBasket: true)
            errorMessage = nil
        } catch {
            list = previous
            return false
        }
        await afterChange?()
        return true
    }

    func add(name: String) async {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            let item = try await source.addShoppingItem(name: trimmed)
            list.items.append(item)
            errorMessage = nil
        } catch {
            errorMessage = "Der Artikel konnte nicht hinzugefügt werden."
            return
        }
        await afterChange?()
    }

    /// Changes name, amount and category of an item. An empty name is refused.
    @discardableResult
    func update(_ item: ShoppingItem, with draft: ShoppingItemDraft) async -> Bool {
        guard let clean = draft.cleaned else {
            errorMessage = "Der Artikel braucht einen Namen."
            return false
        }
        let previous = list
        list.apply(clean, to: item.id)
        do {
            try await source.updateShoppingItem(id: item.id, draft: clean)
            errorMessage = nil
        } catch {
            list = previous
            errorMessage = "Die Änderung konnte nicht gespeichert werden."
            return false
        }
        await afterChange?()
        return true
    }

    @discardableResult
    func delete(_ item: ShoppingItem) async -> Bool {
        let previous = list
        list.remove(item.id)
        deletedIds.insert(item.id)
        do {
            try await source.deleteShoppingItem(id: item.id)
            errorMessage = nil
        } catch {
            deletedIds.remove(item.id)
            list = previous
            errorMessage = "Der Artikel konnte nicht gelöscht werden."
            return false
        }
        await afterChange?()
        return true
    }
}
