import Foundation

/// Which person's list on the tasks page is folded. Everything is open to begin with; a folded list stays folded the
/// next time the app is opened.
struct LaneFolding {
    private static let key = "collapsedTaskLanes"
    private let defaults: UserDefaults
    private var collapsed: Set<String>

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        collapsed = Set(defaults.stringArray(forKey: Self.key) ?? [])
    }

    func isCollapsed(_ name: String) -> Bool {
        collapsed.contains(name)
    }

    mutating func toggle(_ name: String) {
        if !collapsed.insert(name).inserted { collapsed.remove(name) }
        defaults.set(collapsed.sorted(), forKey: Self.key)
    }
}
