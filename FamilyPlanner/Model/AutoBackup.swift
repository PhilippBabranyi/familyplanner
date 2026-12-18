import Foundation

/// A backup the app makes by itself: when the app is opened and the newest backup is a week old (or there is none),
/// it writes the same file as "Backup erstellen" into the app's Documents folder. That folder shows up in the
/// Files app under "Auf meinem iPhone > Familienplaner" and is part of the iCloud device backup.
struct AutoBackup {
    static let interval: TimeInterval = 7 * 24 * 3600
    static let keep = 8
    static let prefix = "familienplaner-backup-"

    let directory: URL

    /// The Documents folder of the app, in a subfolder so that it stays tidy.
    static func standard() -> AutoBackup {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return AutoBackup(directory: documents.appendingPathComponent("Backups", isDirectory: true))
    }

    /// Makes a backup if the newest one is older than a week. Returns the file if one was written.
    /// Anything that goes wrong leaves the old backups untouched and returns nil: this must never disturb the app.
    @discardableResult
    func runIfDue(source: FamilyDataSource, now: Date = Date()) async -> URL? {
        guard isDue(now: now) else { return nil }
        do {
            let data = try await FamilyBackup.make(from: source, now: now)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appendingPathComponent(FamilyBackup.fileName(now: now))
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            prune()
            return url
        } catch {
            return nil
        }
    }

    func isDue(now: Date) -> Bool {
        guard let newest = files().first, let made = newest.date else { return true }
        return now.timeIntervalSince(made) >= Self.interval
    }

    /// Backup files, newest first, by the day in their name.
    func files() -> [(url: URL, date: Date?)] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return urls
            .filter { $0.lastPathComponent.hasPrefix(Self.prefix) && $0.pathExtension == "json" }
            .map { ($0, Self.day(of: $0)) }
            .sorted { $0.0.lastPathComponent > $1.0.lastPathComponent }
    }

    /// Keeps the newest few files, so that the folder does not grow forever.
    private func prune() {
        for old in files().dropFirst(Self.keep) {
            try? FileManager.default.removeItem(at: old.url)
        }
    }

    private static func day(of url: URL) -> Date? {
        let name = url.deletingPathExtension().lastPathComponent.dropFirst(prefix.count)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter.date(from: String(name))
    }
}
