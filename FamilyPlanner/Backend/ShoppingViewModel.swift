import Foundation

/// The shared shopping list.
@MainActor
final class ShoppingViewModel: ObservableObject {
    @Published private(set) var list = ShoppingList(items: [])
    @Published private(set) var errorMessage: String?

    private let source: FamilyDataSource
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
        }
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
        }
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
            return true
        } catch {
            list = previous
            errorMessage = "Die Änderung konnte nicht gespeichert werden."
            return false
        }
    }

    @discardableResult
    func delete(_ item: ShoppingItem) async -> Bool {
        let previous = list
        list.remove(item.id)
        deletedIds.insert(item.id)
        do {
            try await source.deleteShoppingItem(id: item.id)
            errorMessage = nil
            return true
        } catch {
            deletedIds.remove(item.id)
            list = previous
            errorMessage = "Der Artikel konnte nicht gelöscht werden."
            return false
        }
    }
}
