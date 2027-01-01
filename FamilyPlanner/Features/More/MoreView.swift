import SwiftUI

/// "Mehr": entry point to the secondary screens.
struct MoreView: View {
    let source: FamilyDataSource
    let open: (Route) -> Void
    let signOut: () -> Void
    @State private var asksToSignOut = false

    var body: some View {
        List {
            PageTitle(tr("Mehr", "More"))
                .listCard()
            moreButton(tr("Anlässe", "Occasions"), systemImage: "gift", id: "open-occasions") { open(.occasions) }
                .listCard()
            moreButton(tr("Familienrat", "Family council"), systemImage: "person.2", id: "open-council") {
                open(.council)
            }
            .listCard()
            moreButton(tr("Benachrichtigungen", "Notifications"), systemImage: "bell", id: "open-notifications") {
                open(.notifications)
            }
            .listCard()
            moreButton(tr("Diagnose", "Diagnostics"), systemImage: "stethoscope", id: "open-diagnosis") {
                open(.diagnosis)
            }
            .listCard()
            BackupButton(source: source).listCard()
            moreButton(tr("Abmelden", "Sign out"), systemImage: "rectangle.portrait.and.arrow.right", id: "sign-out") {
                asksToSignOut = true
            }
            .listCard()
            listEnd()
        }
        .screenList(spacing: 14)
        .accessibilityIdentifier("screen-more")
        // The button looks like the others and sits right below them: one wrong tap must not sign anybody out.
        .alert(tr("Abmelden?", "Sign out?"), isPresented: $asksToSignOut) {
            Button(tr("Abmelden", "Sign out"), role: .destructive, action: signOut)
            Button(tr("Abbrechen", "Cancel"), role: .cancel) {}
        } message: {
            Text(tr("Zum Anmelden brauchst du wieder E-Mail und Passwort.",
                    "To sign in again you need your email and password."))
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
