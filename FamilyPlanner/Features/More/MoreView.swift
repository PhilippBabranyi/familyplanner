import SwiftUI

/// "Mehr": entry point to the secondary screens.
struct MoreView: View {
    let source: FamilyDataSource
    let open: (Route) -> Void
    let signOut: () -> Void
    @State private var asksToSignOut = false

    var body: some View {
        List {
            PageTitle("Mehr")
                .listCard()
            moreButton("Anlässe", systemImage: "gift", id: "open-occasions") { open(.occasions) }
                .listCard()
            moreButton("Familienrat", systemImage: "person.2", id: "open-council") { open(.council) }
                .listCard()
            moreButton("Benachrichtigungen", systemImage: "bell", id: "open-notifications") { open(.notifications) }
                .listCard()
            moreButton("Diagnose", systemImage: "stethoscope", id: "open-diagnosis") { open(.diagnosis) }
                .listCard()
            BackupButton(source: source).listCard()
            moreButton("Abmelden", systemImage: "rectangle.portrait.and.arrow.right", id: "sign-out") {
                asksToSignOut = true
            }
            .listCard()
            listEnd()
        }
        .screenList(spacing: 14)
        .accessibilityIdentifier("screen-more")
        // The button looks like the others and sits right below them: one wrong tap must not sign anybody out.
        .alert("Abmelden?", isPresented: $asksToSignOut) {
            Button("Abmelden", role: .destructive, action: signOut)
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Zum Anmelden brauchst du wieder E-Mail und Passwort.")
        }
    }

    private func moreButton(
        _ title: String,
        systemImage: String,
        id: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.app(.detail, .semibold))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Theme.surface, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}
