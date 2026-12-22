import Foundation

/// What the AI gets of an item when a list is sorted.
struct ListSortItem: Encodable, Equatable {
    let id: String
    let name: String
    let quantity: String
    let section: String
}

/// Two entries that are the same thing: `keepId` stays with the given name and amount, `removeIds` go.
struct ListSortMerge: Codable, Equatable {
    let keepId: String
    let removeIds: [String]
    let name: String
    let quantity: String
}

/// The AI's proposal: the items in the new order, each with its heading, and the doubles it found.
/// Nothing is changed until the person agrees.
struct ListSortProposal: Decodable, Equatable {
    let placements: [ListItemPlacement]
    let merges: [ListSortMerge]

    init(placements: [ListItemPlacement], merges: [ListSortMerge]) {
        self.placements = placements
        self.merges = merges
    }
}

struct ListSortAnswer: Decodable {
    let sorted: ListSortProposal?
}

/// The body for sorting a list.
struct ListSortBody: Encodable {
    struct Content: Encodable {
        let kind: String
        let items: [ListSortItem]
    }

    let sortList: Content
}

/// One heading of the preview with the names under it.
struct ListSortPreviewSection: Identifiable, Equatable {
    let title: String
    let names: [String]
    var id: String { title }
}

extension FamilyDataSource {
    /// Sources without an AI (tests) cannot sort. The real one: the AI proposes an order and headings for the open
    /// items of a list. Nothing is saved; nil means no proposal.
    func sortList(kind: String, items: [ListSortItem]) async throws -> ListSortProposal? {
        throw DataSourceError.unsupported
    }
}

extension CustomListContent {
    /// The open items as the AI gets them.
    var sortRequestItems: [ListSortItem] {
        items.filter { !$0.isDone }.map {
            ListSortItem(id: $0.id, name: $0.name, quantity: $0.quantity, section: $0.section)
        }
    }

    /// The list after the proposal: doubles merged, open items in the proposed order under the proposed headings,
    /// everything else (ticked-off items, items the proposal does not know) behind them, unchanged.
    func applying(_ proposal: ListSortProposal) -> CustomListContent {
        var byId: [String: CustomListItem] = [:]
        items.forEach { byId[$0.id] = $0 }
        var removed = Set<String>()
        for merge in proposal.merges {
            guard var keeper = byId[merge.keepId], !keeper.isDone else { continue }
            let doubles = merge.removeIds.filter { byId[$0] != nil && !(byId[$0]?.isDone ?? true) }
            guard !doubles.isEmpty else { continue }
            let name = merge.name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty { keeper.name = name }
            if !merge.quantity.isEmpty { keeper.quantity = merge.quantity }
            byId[keeper.id] = keeper
            removed.formUnion(doubles)
        }
        var result: [CustomListItem] = []
        var placed = Set<String>()
        for placement in proposal.placements {
            guard var item = byId[placement.id], !item.isDone, !removed.contains(item.id),
                  placed.insert(item.id).inserted else { continue }
            item.section = CustomListContent.storedSection(forTitle: placement.section)
            result.append(item)
        }
        for item in items where !placed.contains(item.id) && !removed.contains(item.id) {
            result.append(byId[item.id] ?? item)
        }
        return CustomListContent(items: result)
    }

    /// The ids of the doubles that the proposal removes.
    func removedIds(by proposal: ListSortProposal) -> Set<String> {
        let kept = Set(applying(proposal).items.map(\.id))
        return Set(items.map(\.id)).subtracting(kept)
    }

    /// Does the proposal change anything at all?
    func isChanged(by proposal: ListSortProposal) -> Bool {
        applying(proposal).items != items
    }

    /// The preview: the headings in the proposed order with the names under them.
    func previewSections(for proposal: ListSortProposal) -> [ListSortPreviewSection] {
        var titles: [String] = []
        var names: [String: [String]] = [:]
        for item in applying(proposal).items where !item.isDone {
            let title = item.section.isEmpty ? CustomListContent.generalTitle : item.section
            if names[title] == nil { titles.append(title) }
            let label = item.quantity.isEmpty ? item.name : "\(item.quantity) \(item.name)"
            names[title, default: []].append(label)
        }
        return titles.map { ListSortPreviewSection(title: $0, names: names[$0] ?? []) }
    }
}
