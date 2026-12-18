import Foundation

/// The place where the app leaves today's snapshot for the Home Screen widget. App and widget are separate
/// programs; they share a folder through the App Group.
struct SnapshotStore {
    static let appGroup = "group.de.babranyi.familyplanner"
    static let fileName = "today-snapshot.json"

    private let directory: URL?

    /// The shared folder of the App Group; nil if the group is not available (then nothing is stored).
    static var shared: SnapshotStore {
        SnapshotStore(directory: FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup))
    }

    init(directory: URL?) {
        self.directory = directory
    }

    private var file: URL? { directory?.appendingPathComponent(Self.fileName) }

    /// Never fails loudly: the app works the same without a widget.
    func save(_ data: Data) {
        guard let file else { return }
        try? data.write(to: file, options: .atomic)
    }

    /// Anything missing or unreadable gives nil, never a crash.
    func load() -> TodaySnapshot? {
        guard let file, let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(TodaySnapshot.self, from: data)
    }
}
