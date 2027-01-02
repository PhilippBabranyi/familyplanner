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
                errorMessage = tr(
                    "Die Liste konnte nicht sortiert werden. Bitte versuche es später noch einmal.",
                    "The list could not be sorted. Please try again later."
                )
                return
            }
            errorMessage = nil
            if content.isChanged(by: proposal) {
                sortProposal = proposal
            } else {
                notice = tr("Die Liste ist schon gut sortiert.", "The list is already well sorted.")
            }
        } catch {
            if isCancellation(error) { return }
            errorMessage = tr(
                "Die Liste konnte nicht sortiert werden. Bitte versuche es später noch einmal.",
                "The list could not be sorted. Please try again later."
            )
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
            notice = removed.isEmpty ? tr(
                "Die Liste ist sortiert.",
                "The list is sorted."
            ) : tr(
                "Sortiert, Doppeltes wurde zusammengefasst.",
                "Sorted, duplicates were merged."
            )
            await afterChange?()
        } catch {
            errorMessage = tr("Das Sortieren konnte nicht gespeichert werden.", "The sorting could not be saved.")
            if let id = openListId, let loaded = try? await source.loadListItems(listId: id) {
                content = CustomListContent(items: loaded.filter { !deletedItemIds.contains($0.id) })
            } else {
                content = before
            }
        }
    }
}
