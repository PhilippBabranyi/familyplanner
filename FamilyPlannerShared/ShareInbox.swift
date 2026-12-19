import Foundation

/// What was shared with the app from another app (a photo, a WhatsApp text) and still waits to be read.
/// The share extension only leaves the item in the shared folder; the app reads it as soon as it is open and signed
/// in. So the extension needs no login of its own.
struct ShareInbox {
    enum Content: Equatable {
        case text(String)
        case photo(Data)
    }

    struct Item: Equatable {
        let id: String
        let content: Content
    }

    static let folderName = "Shared"
    /// More waiting items than this are not kept: the oldest go first.
    static let maxItems = 20
    static let maxTextCharacters = 20_000

    private let directory: URL?

    /// The folder of the App Group; nil if the group is not available (then nothing is stored).
    static var shared: ShareInbox {
        let group = SnapshotStore.appGroup
        return ShareInbox(directory: FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group))
    }

    init(directory: URL?) {
        self.directory = directory
    }

    private var folder: URL? {
        guard let directory else { return nil }
        let folder = directory.appendingPathComponent(Self.folderName, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// Keeps a text for the app. False if it is empty, too long or could not be stored.
    @discardableResult
    func add(text: String, now: Date = Date()) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= Self.maxTextCharacters else { return false }
        return write(Data(trimmed.utf8), ext: "txt", now: now)
    }

    /// Keeps a photo (already a JPEG) for the app. False if it is empty or could not be stored.
    @discardableResult
    func add(photo: Data, now: Date = Date()) -> Bool {
        guard !photo.isEmpty else { return false }
        return write(photo, ext: "jpg", now: now)
    }

    /// The waiting items, oldest first. Unreadable files are skipped.
    func items() -> [Item] {
        guard let folder, let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else {
            return []
        }
        return names.sorted().compactMap { name in
            let url = folder.appendingPathComponent(name)
            guard let data = try? Data(contentsOf: url) else { return nil }
            switch url.pathExtension {
            case "txt":
                guard let text = String(bytes: data, encoding: .utf8) else { return nil }
                return Item(id: name, content: .text(text))
            case "jpg": return Item(id: name, content: .photo(data))
            default: return nil
            }
        }
    }

    /// Forgets an item once the app has dealt with it.
    func remove(_ item: Item) {
        guard let folder else { return }
        try? FileManager.default.removeItem(at: folder.appendingPathComponent(item.id))
    }

    private func write(_ data: Data, ext: String, now: Date) -> Bool {
        guard let folder else { return false }
        // The time first, so that sorting the names is sorting by age.
        let stamp = String(format: "%013d", Int(now.timeIntervalSince1970 * 1000))
        let url = folder.appendingPathComponent("\(stamp)-\(UUID().uuidString).\(ext)")
        do {
            try data.write(to: url, options: .atomic)
        } catch {
            return false
        }
        trim()
        return true
    }

    private func trim() {
        guard let folder, let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return }
        let excess = names.count - Self.maxItems
        guard excess > 0 else { return }
        for name in names.sorted().prefix(excess) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }
}
