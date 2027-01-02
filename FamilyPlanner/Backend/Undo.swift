import Foundation

/// Something that was just deleted can be taken back for a few seconds. Every page deletes at once for that reason; the
/// question before deleting is only left where more than one thing goes, or where nothing can be taken back.
@MainActor
protocol UndoOffering: AnyObject {
    /// The name of what was deleted, as long as it can still be taken back.
    var undoOffer: String? { get }
    func undoDelete() async -> Bool
    func dismissUndo()
}

extension WeekViewModel: UndoOffering {}
extension TasksViewModel: UndoOffering {}

/// An entry that was deleted from a list, with everything that is needed to put it back to its place.
struct RemovedListItem {
    let item: CustomListItem
    let listId: String
    let index: Int
}

extension ListsViewModel: UndoOffering {
    func undoDelete() async -> Bool {
        guard let removed = removedItem else { return false }
        let title = undoOffer
        dismissUndo()
        do {
            var item = try await source.addListItem(listId: removed.listId, draft: removed.item.draft)
            if removed.item.isDone {
                try await source.setListItemDone(id: item.id, done: true)
                item.isDone = true
            }
            errorMessage = nil
            if openListId == removed.listId {
                content.items.insert(item, at: min(removed.index, content.items.count))
                // Only the order; the entry itself is back already.
                try? await source.placeListItems(
                    content.items.map { ListItemPlacement(id: $0.id, section: $0.section) }
                )
            }
            await afterChange?()
            return true
        } catch {
            removedItem = removed
            undoOffer = title
            errorMessage = tr("Der Eintrag konnte nicht wiederhergestellt werden.", "The item could not be restored.")
            return false
        }
    }

    func dismissUndo() {
        removedItem = nil
        undoOffer = nil
    }
}

extension OccasionsModel: UndoOffering {
    func undoDelete() async -> Bool {
        guard let draft = removedOccasion else { return false }
        let name = undoOffer
        dismissUndo()
        if await save(draft) { return true }
        removedOccasion = draft
        undoOffer = name
        return false
    }

    func dismissUndo() {
        removedOccasion = nil
        undoOffer = nil
    }
}
