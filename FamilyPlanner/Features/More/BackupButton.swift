import SwiftUI

/// "Backup erstellen": reads all data, writes one JSON file and offers it to the share sheet (Files, AirDrop, mail).
struct BackupButton: View {
    let source: FamilyDataSource
    @State private var file: URL?
    @State private var working = false
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let file {
                ShareLink(item: file) {
                    label(tr("Backup sichern", "Save backup"), systemImage: "square.and.arrow.up")
                }
                .accessibilityIdentifier("backup-share")
            } else {
                Button {
                    Task { await make() }
                } label: {
                    label(
                        working
                            ? tr("Backup wird erstellt …", "Creating backup …")
                            : tr("Backup erstellen", "Create backup"),
                        systemImage: "externaldrive"
                    )
                }
                .buttonStyle(.plain)
                .disabled(working)
                .accessibilityIdentifier("backup-make")
            }
            if failed {
                Text(tr("Das Backup konnte nicht erstellt werden. Bitte später noch einmal versuchen.",
                     "The backup could not be created. Please try again later."))
                    .font(.app(.small))
                    .foregroundStyle(Theme.pickupOpen)
            }
        }
    }

    private func label(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.app(.detail, .semibold))
            .foregroundStyle(Theme.text)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Theme.surface, in: Capsule())
    }

    private func make() async {
        working = true
        failed = false
        defer { working = false }
        do {
            let now = Date()
            let data = try await FamilyBackup.make(from: source, now: now)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(FamilyBackup.fileName(now: now))
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            file = url
        } catch {
            failed = true
        }
    }
}
