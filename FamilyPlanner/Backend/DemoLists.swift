import Foundation

extension DemoDataSource {
    func setRecipeToRead(_ recipe: Recipe?) { recipeToRead = recipe }
    func setRecipeFails(_ fails: Bool) { recipeFails = fails }
    func setReorderFails(_ fails: Bool) { reorderFails = fails }
    func setArchiveFails(_ fails: Bool) { archiveFails = fails }
    func setAddFails(_ fails: Bool) { addFails = fails }
    func setSlowAdd(_ time: Duration) { slowAdd = time }
    func setSortAnswer(_ answer: Result<ListSortProposal?, Error>?) { sortAnswer = answer }

    func sortList(kind: String, items: [ListSortItem]) async throws -> ListSortProposal? {
        if let sortAnswer { return try sortAnswer.get() }
        var seen: [String: String] = [:]
        var merges: [String: [String]] = [:]
        for item in items {
            let key = item.name.lowercased()
            if let first = seen[key] { merges[first, default: []].append(item.id) } else { seen[key] = item.id }
        }
        let removed = Set(merges.values.flatMap { $0 })
        let ordered = items.filter { !removed.contains($0.id) }
            .sorted { ($0.section, $0.name) < ($1.section, $1.name) }
        return ListSortProposal(
            placements: ordered.map { ListItemPlacement(id: $0.id, section: $0.section) },
            merges: items.compactMap { item in
                merges[item.id].map { ListSortMerge(keepId: item.id, removeIds: $0, name: item.name, quantity: "") }
            }
        )
    }

    func readRecipe(_ jpeg: Data) async throws -> Recipe? {
        if recipeFails { throw DataSourceError.unsupported }
        return recipeToRead
    }

    func loadLists() async throws -> [CustomList] { customLists }

    func createList(name: String, kind: CustomListKind) async throws -> CustomList {
        let list = CustomList(id: UUID().uuidString, name: name, kind: kind)
        customLists.append(list)
        return list
    }

    func renameList(id: String, name: String) async throws {
        guard let index = customLists.firstIndex(where: { $0.id == id }) else { return }
        customLists[index].name = name
    }

    func setListArchived(id: String, archived: Bool) async throws {
        if archiveFails { throw DataSourceError.unsupported }
        guard let index = customLists.firstIndex(where: { $0.id == id }) else { return }
        customLists[index].isArchived = archived
    }

    func deleteList(id: String) async throws {
        customLists.removeAll { $0.id == id }
        customItems[id] = nil
    }

    func loadListItems(listId: String) async throws -> [CustomListItem] {
        let snapshot = customItems[listId] ?? []
        try await pauseForSlowRead()
        return snapshot
    }

    func addListItem(listId: String, draft: CustomListItemDraft) async throws -> CustomListItem {
        if addFails { throw DataSourceError.unsupported }
        if let time = slowAdd {
            slowAdd = nil
            try await Task.sleep(for: time)
        }
        let item = CustomListItem(
            id: UUID().uuidString, name: draft.name, quantity: draft.quantity, note: draft.note,
            section: draft.section, assigneeId: draft.assigneeId
        )
        customItems[listId, default: []].append(item)
        return item
    }

    func updateListItem(id: String, draft: CustomListItemDraft) async throws {
        for (listId, items) in customItems {
            guard let index = items.firstIndex(where: { $0.id == id }) else { continue }
            customItems[listId]?[index].apply(draft)
        }
    }

    func setListItemDone(id: String, done: Bool) async throws {
        for (listId, items) in customItems {
            guard let index = items.firstIndex(where: { $0.id == id }) else { continue }
            customItems[listId]?[index].isDone = done
        }
    }

    func deleteListItem(id: String) async throws {
        for listId in customItems.keys { customItems[listId]?.removeAll { $0.id == id } }
    }

    func placeListItems(_ placements: [ListItemPlacement]) async throws {
        if reorderFails { throw DataSourceError.unsupported }
        let ids = placements.map(\.id)
        for (listId, items) in customItems {
            let wanted: [CustomListItem] = placements.compactMap { placement in
                guard var item = items.first(where: { $0.id == placement.id }) else { return nil }
                item.section = placement.section
                return item
            }
            guard !wanted.isEmpty else { continue }
            customItems[listId] = wanted + items.filter { !ids.contains($0.id) }
        }
    }
}
