import Foundation

extension DemoData {
    /// The lists the demo starts with. Normally none. A UI test that needs long lists passes `-seed-long-lists`, so
    /// that it does not spend minutes typing them in: "Lange Liste" with 20 entries, "Einkauf" with a double and
    /// 14 more lists, so that the overview has to scroll.
    static var launchLists: (lists: [CustomList], items: [String: [CustomListItem]]) {
        guard ProcessInfo.processInfo.arguments.contains("-seed-long-lists") else { return ([], [:]) }
        var lists = [
            CustomList(id: "seed-long", name: "Lange Liste", kind: .general),
            CustomList(id: "seed-shop", name: "Einkauf", kind: .shopping)
        ]
        var items: [String: [CustomListItem]] = [:]
        items["seed-long"] = (1...20).map {
            CustomListItem(id: "long-\($0)", name: "Eintrag \(String(format: "%02d", $0))")
        }
        items["seed-shop"] = [
            CustomListItem(id: "shop-1", name: "Tomaten", section: ShoppingGroup.produce.rawValue),
            CustomListItem(id: "shop-2", name: "Mehl", section: ShoppingGroup.baking.rawValue),
            CustomListItem(id: "shop-3", name: "Tomaten", section: ShoppingGroup.produce.rawValue)
        ]
        for number in 1...14 {
            let name = "Liste \(String(format: "%02d", number))"
            lists.append(CustomList(id: "seed-\(number)", name: name, kind: .general))
        }
        return (lists, items)
    }
}
