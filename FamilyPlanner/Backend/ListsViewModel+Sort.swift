import Foundation

extension ListsViewModel {
    /// Asks the AI how the open items could be sorted. Nothing changes yet: `sortProposal` is only shown.
    func proposeSort(for list: CustomList) async {
        notice = nil
        guard content.items.filter({ !$0.isDone }).count > 1 else {
            notice = "Es gibt nichts zu sortieren."
            return
        }
        isSorting = true
        defer { isSorting = false }
        do {
            let items = content.sortRequestItems
            guard let proposal = try await source.sortList(kind: list.kind.databaseValue, items: items) else {
                errorMessage = "Die Liste konnte nicht sortiert werden. Bitte versuche es später noch einmal."
                return
            }
            errorMessage = nil
            if content.isChanged(by: proposal) {
                sortProposal = proposal
            } else {
                notice = "Die Liste ist schon gut sortiert."
            }
        } catch {
            if isCancellation(error) { return }
            errorMessage = "Die Liste konnte nicht sortiert werden. Bitte versuche es später noch einmal."
        }
    }

    func discardSort() {
        sortProposal = nil
    }

    /// Saves the proposal: doubles are merged, then order and headings are written. If something fails the list is
    /// loaded again, so that it shows what is really saved.
    func applySort() async {
        guard let proposal = sortProposal else { return }
        sortProposal = nil
        let before = content
        let after = before.applying(proposal)
        let removed = before.removedIds(by: proposal)
        content = after
        do {
            for merge in proposal.merges {
                guard let item = after.items.first(where: { $0.id == merge.keepId }) else { continue }
                try await source.updateListItem(id: item.id, draft: item.draft)
            }
            for id in removed {
                try await source.deleteListItem(id: id)
                deletedItemIds.insert(id)
            }
            try await source.placeListItems(after.items.map { ListItemPlacement(id: $0.id, section: $0.section) })
            errorMessage = nil
            notice = removed.isEmpty ? "Die Liste ist sortiert." : "Sortiert, Doppeltes wurde zusammengefasst."
            await afterChange?()
        } catch {
            errorMessage = "Das Sortieren konnte nicht gespeichert werden."
            if let id = openListId, let loaded = try? await source.loadListItems(listId: id) {
                content = CustomListContent(items: loaded.filter { !deletedItemIds.contains($0.id) })
            } else {
                content = before
            }
        }
    }
}
