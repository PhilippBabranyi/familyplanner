import SwiftUI

/// "Mehr > Benachrichtigungen": which pushes this person gets. The times stay the same for everybody.
struct NotificationsView: View {
    @StateObject private var model: PushSettingsModel
    let back: () -> Void

    init(source: FamilyDataSource, back: @escaping () -> Void) {
        _model = StateObject(wrappedValue: PushSettingsModel(source: source))
        self.back = back
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Button(action: back) {
                    Label("Mehr", systemImage: "chevron.left")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }
                .accessibilityIdentifier("notifications-back")
                Text("Benachrichtigungen")
                    .font(Theme.display(32))
                    .foregroundStyle(Theme.text)
                Text("Das gilt nur für dich. Die Uhrzeiten sind für alle gleich.")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.muted)
                if let message = model.errorMessage {
                    Text(message)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.pickupOpen)
                        .accessibilityIdentifier("notifications-error")
                }
                ForEach(PushKind.allCases) { kind in
                    row(kind)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 120)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task { await model.load() }
    }

    private func row(_ kind: PushKind) -> some View {
        Toggle(isOn: Binding(
            get: { model.preferences.isOn(kind) },
            set: { value in Task { await model.set(kind, enabled: value) } }
        )) {
            VStack(alignment: .leading, spacing: 2) {
                Text(kind.title).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.text)
                Text(kind.detail).font(.system(size: 13)).foregroundStyle(Theme.muted)
            }
        }
        .tint(Theme.accent)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityIdentifier("push-\(kind.rawValue)")
    }
}
