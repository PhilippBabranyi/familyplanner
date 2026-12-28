import Foundation

/// The free-form lists: the overview and the items of the list that is open.
@MainActor
final class ListsViewModel: ObservableObject {
    @Published private(set) var lists: [CustomList] = []
    @Published var content = CustomListContent(items: [])
    @Published private(set) var members: [Member] = []
    @Published var errorMessage: String?
    /// A short confirmation of the last action ("3 Aufgaben angelegt"), cleared when a list is opened.
    @Published var notice: String?
    /// The AI's proposal for the open list; shown as a preview until the person agrees or cancels.
    @Published var sortProposal: ListSortProposal?
    @Published var isSorting = false
    /// How much is still open, by list id: the news on Home. Lists without open items are missing.
    @Published private(set) var openCounts: [String: Int] = [:]

    /// Called after every change of a list (not after loading), so that the watch shows the new state.
    var afterChange: (() async -> Void)?

    let source: FamilyDataSource
    /// Items that were deleted here. An answer that was asked for before the deletion must not bring them back.
    var deletedItemIds: Set<String> = []
    var openListId: String?

    init(source: FamilyDataSource) {
        self.source = source
    }

    func load() async {
        do {
            lists = try await source.loadLists()
            members = (try? await source.loadMembers()) ?? members
            errorMessage = nil
        } catch {
            if isCancellation(error) { return }
            errorMessage = MissingMigration.message("Die Listen konnten nicht geladen werden.", error: error)
        }
    }

    /// The lists and how much is open in them. If the numbers cannot be read, the last ones stay.
    func loadNews() async {
        await load()
        if let counts = try? await source.loadOpenListItemCounts() { openCounts = counts }
    }

    /// Fills the news from the answers kept on the phone, before the real load has asked the server.
    func loadNewsFromCache() async {
        guard lists.isEmpty else { return }
        guard let kept = try? await CacheFirst.run({ try await source.loadLists() }), lists.isEmpty else { return }
        let counts = try? await CacheFirst.run { try await source.loadOpenListItemCounts() }
        guard lists.isEmpty else { return }
        lists = kept
        openCounts = counts ?? [:]
    }

    /// Another list starts empty. The list that is shown already keeps its entries while they are loaded again;
    /// otherwise it would lose its place whenever one comes back to it.
    func startShowing(_ list: CustomList) {
        if openListId != list.id { content = CustomListContent(items: []) }
        notice = nil
        sortProposal = nil
        openListId = list.id
    }

    func open(_ list: CustomList) async {
        startShowing(list)
        await reload(list)
    }

    /// Loads the entries of the list again. Only the list that is open counts: the page of the one before may ask once
    /// more while it goes away, and its entries must not appear under the name of the new one.
    func reload(_ list: CustomList) async {
        guard openListId == list.id else { return }
        notice = nil
        sortProposal = nil
        do {
            let loaded = try await source.loadListItems(listId: list.id)
            guard openListId == list.id else { return }
            content = CustomListContent(items: loaded.filter { !deletedItemIds.contains($0.id) })
            errorMessage = nil
        } catch {
            if isCancellation(error) || openListId != list.id { return }
            errorMessage = MissingMigration.message("Die Liste konnte nicht geladen werden.", error: error)
        }
    }

    @discardableResult
    func create(name: String, kind: CustomListKind = .general) async -> CustomList? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        do {
            let list = try await source.createList(name: trimmed, kind: kind)
            lists.append(list)
            errorMessage = nil
            await afterChange?()
            return list
        } catch {
            errorMessage = "Die Liste konnte nicht angelegt werden."
            return nil
        }
    }

    /// Gives the list a new name. An empty name is refused.
    @discardableResult
    func rename(_ list: CustomList, to name: String) async -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "Die Liste braucht einen Namen."
            return false
        }
        do {
            try await source.renameList(id: list.id, name: trimmed)
            if let index = lists.firstIndex(where: { $0.id == list.id }) { lists[index].name = trimmed }
            errorMessage = nil
            await afterChange?()
            return true
        } catch {
            errorMessage = "Die Liste konnte nicht umbenannt werden."
            return false
        }
    }

    /// The lists that are in use, and the finished ones in the archive.
    var openLists: [CustomList] { lists.filter { !$0.isArchived } }
    var archivedLists: [CustomList] { lists.filter(\.isArchived) }

    /// Puts a finished list into the archive, or takes it out again. Shown at once, undone if saving fails.
    @discardableResult
    func setArchived(_ list: CustomList, _ archived: Bool) async -> Bool {
        guard let index = lists.firstIndex(where: { $0.id == list.id }) else { return false }
        let previous = lists
        lists[index].isArchived = archived
        do {
            try await source.setListArchived(id: list.id, archived: archived)
            errorMessage = nil
            await afterChange?()
            return true
        } catch {
            lists = previous
            errorMessage = archived ? "Die Liste konnte nicht archiviert werden."
                : "Die Liste konnte nicht wieder geöffnet werden."
            return false
        }
    }

    @discardableResult
    func delete(_ list: CustomList) async -> Bool {
        do {
            try await source.deleteList(id: list.id)
            lists.removeAll { $0.id == list.id }
            errorMessage = nil
            await afterChange?()
            return true
        } catch {
            errorMessage = "Die Liste konnte nicht gelöscht werden."
            return false
        }
    }

    @discardableResult
    func add(_ draft: CustomListItemDraft, to list: CustomList) async -> Bool {
        guard var cleaned = draft.cleaned else { return false }
        if cleaned.section.isEmpty { cleaned.section = list.kind.defaultSection(for: cleaned.name) }
        do {
            content.items.append(try await source.addListItem(listId: list.id, draft: cleaned))
            errorMessage = nil
            await afterChange?()
            return true
        } catch {
            errorMessage = "Der Eintrag konnte nicht hinzugefügt werden."
            return false
        }
    }

    /// Saves the changes of an item; whether it is ticked off stays.
    @discardableResult
    func update(_ item: CustomListItem, with draft: CustomListItemDraft) async -> Bool {
        guard let cleaned = draft.cleaned, let index = content.items.firstIndex(where: { $0.id == item.id }) else {
            return false
        }
        do {
            try await source.updateListItem(id: item.id, draft: cleaned)
            content.items[index].apply(cleaned)
            errorMessage = nil
            await afterChange?()
            return true
        } catch {
            errorMessage = "Die Änderung konnte nicht gespeichert werden."
            return false
        }
    }

    func toggle(_ item: CustomListItem) async {
        guard let index = content.items.firstIndex(where: { $0.id == item.id }) else { return }
        let previous = content
        content.items[index].isDone.toggle()
        do {
            try await source.setListItemDone(id: item.id, done: content.items[index].isDone)
            errorMessage = nil
            await afterChange?()
        } catch {
            content = previous
            errorMessage = "Die Änderung konnte nicht gespeichert werden."
        }
    }

    /// Dragging: the open items of one heading in a new order. `from` and `to` are as in `onMove`.
    func reorder(section title: String, from offsets: IndexSet, to destination: Int) async {
        await save(order: content.reordered(section: title, from: offsets, to: destination))
    }

    /// Puts the item under another heading, at the end of it.
    func move(_ item: CustomListItem, toSection title: String) async {
        guard item.section != CustomListContent.storedSection(forTitle: title) else { return }
        await save(order: content.moving(itemId: item.id, toSection: title))
    }

    /// Shows the new order at once and saves it; if saving fails, the old order is back.
    private func save(order: [CustomListItem]) async {
        let previous = content
        content.items = order
        do {
            try await source.placeListItems(order.map { ListItemPlacement(id: $0.id, section: $0.section) })
            errorMessage = nil
            await afterChange?()
        } catch {
            content = previous
            errorMessage = "Die Reihenfolge konnte nicht gespeichert werden."
        }
    }

    /// A tap on the watch: the item is ticked off, and stays so if it already is. True if it is done and the request
    /// can be forgotten, false if it has to be tried again later.
    func tick(itemId: String) async -> Bool {
        do {
            try await source.setListItemDone(id: itemId, done: true)
        } catch {
            return false
        }
        if let index = content.items.firstIndex(where: { $0.id == itemId }) { content.items[index].isDone = true }
        errorMessage = nil
        await afterChange?()
        return true
    }

    func remove(_ item: CustomListItem) async {
        let previous = content
        content.items.removeAll { $0.id == item.id }
        deletedItemIds.insert(item.id)
        do {
            try await source.deleteListItem(id: item.id)
            errorMessage = nil
            await afterChange?()
        } catch {
            deletedItemIds.remove(item.id)
            content = previous
            errorMessage = "Der Eintrag konnte nicht gelöscht werden."
        }
    }

    /// Makes a task of every open item of the open list. Returns how many were made.
    @discardableResult
    func makeTasks() async -> Int {
        var made = 0
        let drafts = content.openTaskDrafts
        guard !drafts.isEmpty else { return 0 }
        for draft in drafts {
            do {
                try await source.saveTask(draft)
                made += 1
            } catch {
                errorMessage = made == 0
                    ? "Die Aufgaben konnten nicht angelegt werden."
                    : "Nur \(made) Aufgaben wurden angelegt."
                return made
            }
        }
        errorMessage = nil
        notice = made == 1 ? "1 Aufgabe angelegt." : "\(made) Aufgaben angelegt."
        return made
    }

    /// A new list with the same items, none of them ticked off. Returns the new list.
    func duplicate(_ list: CustomList, as name: String) async -> CustomList? {
        do {
            let drafts = CustomListContent(items: try await source.loadListItems(listId: list.id)).templateCopy
            guard let copy = await create(name: name, kind: list.kind) else { return nil }
            for draft in drafts { _ = try await source.addListItem(listId: copy.id, draft: draft) }
            errorMessage = nil
            return copy
        } catch {
            errorMessage = "Die Liste konnte nicht kopiert werden."
            await load()
            return nil
        }
    }
}
