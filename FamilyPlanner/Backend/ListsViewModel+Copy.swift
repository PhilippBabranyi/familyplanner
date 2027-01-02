import Foundation

/// What is made out of a whole list: tasks, or a second list.
extension ListsViewModel {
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
                    ? tr("Die Aufgaben konnten nicht angelegt werden.", "The tasks could not be created.")
                    : tr("Nur \(made) Aufgaben wurden angelegt.", "Only \(made) tasks were created.")
                return made
            }
        }
        errorMessage = nil
        notice = made == 1 ? tr(
            "1 Aufgabe angelegt.",
            "1 task created."
        ) : tr(
            "\(made) Aufgaben angelegt.",
            "\(made) tasks created."
        )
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
            errorMessage = tr("Die Liste konnte nicht kopiert werden.", "The list could not be copied.")
            await load()
            return nil
        }
    }
}
