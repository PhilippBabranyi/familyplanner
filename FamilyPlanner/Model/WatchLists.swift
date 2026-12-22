import Foundation

enum WatchLists {
    /// Reads the lists with their items for the watch. Nil if anything cannot be read: no list on the watch is better
    /// than a wrong one.
    static func load(from source: FamilyDataSource) async -> [TodaySnapshot.WatchList]? {
        guard let all = try? await source.loadLists() else { return nil }
        let lists = all.filter { !$0.isArchived }
        var pairs: [(list: CustomList, items: [CustomListItem])] = []
        for list in lists.prefix(TodaySnapshot.watchListLimit) {
            guard let items = try? await source.loadListItems(listId: list.id) else { return nil }
            pairs.append((list, items))
        }
        return TodaySnapshot.watchLists(pairs)
    }
}
