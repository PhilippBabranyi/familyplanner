import Foundation

/// An ingredient in the sheet: the line and whether it goes onto the list.
struct RecipeItem: Identifiable, Equatable {
    let line: RecipeLine
    var isSelected: Bool
    /// What the list already says about this ingredient, nil if it is not on it.
    var hint: String?

    var id: Int { line.id }
    var name: String { line.name }
    var quantity: String { line.quantity }
    var section: String { line.section }
}

/// Where the ingredients go: onto a shopping list that exists, or onto a new one.
enum RecipeTarget: Hashable {
    case list(CustomList)
    case new
}

struct RecipeAddResult: Equatable {
    let listName: String
    /// New entries.
    let added: Int
    /// Entries on the list whose amount was added up.
    let merged: Int
    /// Not touched: on the list already and no amount to add.
    let skipped: Int
}

/// A photo of a recipe becomes ingredients for a number of people, which the person puts on a shopping list.
@MainActor
final class RecipeViewModel: ObservableObject {
    static let newListDefaultName = "Einkauf"

    @Published private(set) var recipe: Recipe?
    @Published private(set) var people = Recipe.defaultPeople
    @Published private(set) var items: [RecipeItem] = []
    @Published private(set) var shoppingLists: [CustomList] = []
    @Published var target: RecipeTarget = .new
    @Published var newListName = RecipeViewModel.newListDefaultName
    @Published private(set) var isReading = false
    @Published private(set) var isAdding = false
    @Published private(set) var message: String?
    @Published private(set) var confirmation: String?

    private let source: FamilyDataSource
    private var unselected: Set<Int> = []
    /// What is on the chosen list now, to show and to add up with.
    private var existing: [CustomListItem] = []

    init(source: FamilyDataSource) {
        self.source = source
    }

    var canAdd: Bool { items.contains(where: \.isSelected) && !isAdding }

    /// Sends the photo and shows the ingredients that come back.
    func read(photo jpeg: Data?) async {
        message = nil
        confirmation = nil
        guard let jpeg, !jpeg.isEmpty else {
            message = tr(
                "Das Foto konnte nicht gelesen werden. Bitte ein anderes versuchen.",
                "The photo could not be read. Please try another one."
            )
            return
        }
        isReading = true
        defer { isReading = false }
        do {
            guard let read = try await source.readRecipe(jpeg) else {
                recipe = nil
                message = tr(
                    "Auf dem Foto habe ich kein Rezept mit Zutaten gefunden.",
                    "I didn't find a recipe with ingredients in the photo."
                )
                return
            }
            recipe = read
            unselected = []
            people = read.suggestedPeople
            rebuild()
        } catch {
            recipe = nil
            message = tr(
                "Das hat nicht geklappt. Bitte gleich noch einmal versuchen.",
                "That didn't work. Please try again in a moment."
            )
        }
    }

    func setPeople(_ count: Int) {
        people = Recipe.clampedPeople(count)
        rebuild()
    }

    func toggle(_ id: Int) {
        if unselected.contains(id) { unselected.remove(id) } else { unselected.insert(id) }
        rebuild()
    }

    /// Looks for the shopping lists that exist; the first one is preselected, without any a new one is offered.
    func loadTargets() async {
        let lists = ((try? await source.loadLists()) ?? []).filter { $0.kind == .shopping && !$0.isArchived }
        shoppingLists = lists
        if case let .list(chosen) = target, lists.contains(chosen) { return }
        target = lists.first.map { .list($0) } ?? .new
        await refreshExisting()
    }

    /// Looks at the chosen list again (after another list was chosen) and updates the hints.
    func refreshExisting() async {
        if case let .list(list) = target {
            existing = (try? await source.loadListItems(listId: list.id)) ?? []
        } else {
            existing = []
        }
        rebuild()
    }

    /// Puts the selected ingredients on the list (a new shopping list if that was chosen). Nil if nothing was done.
    @discardableResult
    func addToList() async -> RecipeAddResult? {
        let chosen = items.filter(\.isSelected)
        guard !chosen.isEmpty, !isAdding else { return nil }
        isAdding = true
        defer { isAdding = false }
        do {
            let list = try await listToAddTo()
            let onList = try await source.loadListItems(listId: list.id)
            let title = recipe?.title ?? ""
            let actions = RecipeMerge.plan(lines: chosen.map(\.line), existing: onList, recipeTitle: title)
            var added = 0, merged = 0, skipped = 0
            for action in actions {
                switch action {
                case let .addNew(line):
                    let draft = CustomListItemDraft(
                        name: line.name, quantity: line.quantity, note: recipe?.title ?? "", section: line.section
                    )
                    _ = try await source.addListItem(listId: list.id, draft: draft)
                    added += 1
                case let .addUp(item, quantity, note):
                    var draft = item.draft
                    draft.quantity = quantity
                    draft.note = note
                    try await source.updateListItem(id: item.id, draft: draft)
                    merged += 1
                case .alreadyThere:
                    skipped += 1
                }
            }
            let result = RecipeAddResult(listName: list.name, added: added, merged: merged, skipped: skipped)
            confirmation = Self.confirmationText(result)
            message = nil
            return result
        } catch {
            message = tr(
                "Die Zutaten konnten nicht auf die Liste gesetzt werden. Bitte noch einmal versuchen.",
                "The ingredients could not be added to the list. Please try again."
            )
            return nil
        }
    }

    static func confirmationText(_ result: RecipeAddResult) -> String {
        var text = switch result.added {
        case 0: tr(
            "Auf der Liste „\(result.listName)“ gibt es keine neuen Zutaten.",
            "There are no new ingredients on the list “\(result.listName)”."
        )
        case 1: tr(
            "1 Zutat steht auf der Liste „\(result.listName)“.",
            "1 ingredient is on the list “\(result.listName)”."
        )
        default: tr(
            "\(result.added) Zutaten stehen auf der Liste „\(result.listName)“.",
            "\(result.added) ingredients are on the list “\(result.listName)”."
        )
        }
        if result.merged > 0 { text += tr(
            " Bei \(result.merged) wurde die Menge ergänzt.",
            " For \(result.merged) the amount was added up."
        ) }
        if result.skipped > 0 {
            text += result.skipped == 1 ? " 1 war schon drauf." : " \(result.skipped) waren schon drauf."
        }
        return text
    }

    private func listToAddTo() async throws -> CustomList {
        if case let .list(list) = target { return list }
        let name = newListName.trimmingCharacters(in: .whitespacesAndNewlines)
        let list = try await source.createList(name: name.isEmpty ? Self.newListDefaultName : name, kind: .shopping)
        shoppingLists.append(list)
        target = .list(list)
        return list
    }

    private func rebuild() {
        items = (recipe?.scaled(to: people) ?? []).map {
            RecipeItem(
                line: $0, isSelected: !unselected.contains($0.id), hint: RecipeMerge.hint(for: $0, existing: existing)
            )
        }
    }
}
