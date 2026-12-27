import SwiftUI

/// Stand-in for screens that are not built yet.
struct PlaceholderView: View {
    let title: String
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(Theme.display(36))
                .foregroundStyle(Theme.text)
            Text(message)
                .font(.system(size: 15))
                .foregroundStyle(Theme.muted)
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// "Mehr": entry point to the secondary screens. Only the way back to the start screen works for now.
struct MoreView: View {
    let source: FamilyDataSource
    let open: (Route) -> Void
    let signOut: () -> Void

    var body: some View {
        List {
            VStack(alignment: .leading, spacing: 14) {
                Text("Mehr")
                    .font(Theme.display(36))
                    .foregroundStyle(Theme.text)
                Text("Reisen und die Bibliothek folgen.")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.muted)
            }
            .listCard(top: 24)
            moreButton("Anlässe", systemImage: "gift", id: "open-occasions") { open(.occasions) }
                .listCard()
            moreButton("Benachrichtigungen", systemImage: "bell", id: "open-notifications") { open(.notifications) }
                .listCard()
            moreButton("Diagnose", systemImage: "stethoscope", id: "open-diagnosis") { open(.diagnosis) }
                .listCard()
            BackupButton(source: source).listCard()
            moreButton("Abmelden", systemImage: "rectangle.portrait.and.arrow.right", id: "sign-out", action: signOut)
                .listCard()
            listEnd()
        }
        .screenList(spacing: 14)
        .accessibilityIdentifier("screen-more")
    }

    private func moreButton(
        _ title: String,
        systemImage: String,
        id: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Theme.surface, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}
