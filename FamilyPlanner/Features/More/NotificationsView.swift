import SwiftUI

/// "Mehr > Benachrichtigungen": which pushes this person gets. The times stay the same for everybody.
struct NotificationsView: View {
    @StateObject private var model: PushSettingsModel

    init(source: FamilyDataSource) {
        _model = StateObject(wrappedValue: PushSettingsModel(source: source))
    }

    var body: some View {
        List {
            SubpageHead(title: tr("Benachrichtigungen", "Notifications")) {
                Text(tr("Das gilt nur für dich. Die Uhrzeiten sind für alle gleich.",
                        "This is just for you. The times are the same for everyone."))
                    .font(.app(.detail))
                    .foregroundStyle(Theme.muted)
                if let message = model.errorMessage {
                    Text(message)
                        .font(.app(.small))
                        .foregroundStyle(Theme.pickupOpen)
                        .accessibilityIdentifier("notifications-error")
                }
            }
            ForEach(PushKind.allCases) { kind in
                row(kind).listCard()
                if kind == .occasions { occasionDaysRow.listCard() }
            }
            listEnd()
        }
        .screenList(spacing: 14)
        .refreshable { await model.load() }
        .task { await model.load() }
        .accessibilityIdentifier("screen-notifications")
    }

    /// Own number of days before for occasions (the day itself always counts).
    private var occasionDaysRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("Anlässe: wie früh", "Occasions: how early"))
                    .font(.app(.body, .semibold)).foregroundStyle(Theme.text)
                Text(tr("Gilt für dich. Am Tag selbst kommt immer eine Erinnerung.",
                        "Applies to you. A reminder always comes on the day itself."))
                    .font(.app(.small)).foregroundStyle(Theme.muted)
            }
            Spacer()
            Picker(tr("Anlässe: wie früh", "Occasions: how early"), selection: Binding(
                get: { model.occasionDays },
                set: { value in Task { await model.setOccasionDays(value) } }
            )) {
                Text(tr("Wie beim Anlass", "As set on the occasion")).tag(Int?.none)
                ForEach(OccasionFormSheet.remindChoices, id: \.self) { days in
                    Text(OccasionFormSheet.remindTitle(days)).tag(Int?.some(days))
                }
            }
            .labelsHidden()
            .tint(Theme.accent)
            .accessibilityIdentifier("occasion-days")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Theme.surface, in: Theme.card)
    }

    private func row(_ kind: PushKind) -> some View {
        Toggle(isOn: Binding(
            get: { model.preferences.isOn(kind) },
            set: { value in Task { await model.set(kind, enabled: value) } }
        )) {
            VStack(alignment: .leading, spacing: 2) {
                Text(kind.title).font(.app(.body, .semibold)).foregroundStyle(Theme.text)
                Text(kind.detail).font(.app(.small)).foregroundStyle(Theme.muted)
            }
        }
        .tint(Theme.accent)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Theme.surface, in: Theme.card)
        .accessibilityIdentifier("push-\(kind.rawValue)")
    }
}
