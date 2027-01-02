import Foundation

/// New entries of a list: from the form and from the field at the bottom of the list.
extension ListsViewModel {
    @discardableResult
    func add(_ draft: CustomListItemDraft, to list: CustomList) async -> Bool {
        guard await store(draft, on: list) != nil else { return false }
        await afterChange?()
        return true
    }

    /// Adds what was typed into the field of the list ("500 g Tomaten"). One after the other, so that quick typing
    /// keeps the order. Returns the new entry, nil if it was empty or could not be saved.
    func quickAdd(_ text: String, to list: CustomList) async -> CustomListItem? {
        guard let draft = QuickEntry.draft(from: text) else { return nil }
        let before = lastQuickAdd
        let adding = Task { () -> CustomListItem? in
            _ = await before?.value
            return await store(draft, on: list)
        }
        lastQuickAdd = adding
        guard let item = await adding.value else { return nil }
        await afterChange?()
        return item
    }

    private func store(_ draft: CustomListItemDraft, on list: CustomList) async -> CustomListItem? {
        guard var cleaned = draft.cleaned else { return nil }
        if cleaned.section.isEmpty { cleaned.section = list.kind.defaultSection(for: cleaned.name) }
        do {
            let item = try await source.addListItem(listId: list.id, draft: cleaned)
            // Another list may have been opened meanwhile.
            if openListId == nil || openListId == list.id { content.items.append(item) }
            errorMessage = nil
            return item
        } catch {
            errorMessage = tr("Der Eintrag konnte nicht hinzugefügt werden.", "The item could not be added.")
            return nil
        }
    }
}
