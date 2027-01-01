import SwiftUI

/// The "Wecker" part of a form: a switch and, when it is on, how many minutes before the time it rings.
/// `available` is false while there is nothing to ring for (nobody, or a person without a phone, is entered, or
/// the time is missing); the switch is then off and says why.
struct AlarmFields: View {
    /// The lead time; nil means the alarm is off.
    @Binding var minutes: Int?
    let available: Bool
    let unavailableHint: String

    static var settingsHint: String {
        tr("Wecker sind für die App ausgeschaltet. Schalte sie in den iOS-Einstellungen unter „Familienplaner“ ein.",
           "Alarms are off for the app. Turn them on in iOS Settings under „Familienplaner“.")
    }
    static let defaultMinutes = 60
    /// 0 means: rings at the time itself.
    static let range = 0...1440

    /// True if the person entered has an account, and so a phone that can ring (children have none).
    static func ringsFor(_ memberId: String?) -> Bool {
        memberId != nil && Member.personId(from: memberId) == nil
    }

    var body: some View {
        Section {
            AlarmRows(minutes: $minutes, available: available)
        } footer: {
            Text(available
                 ? tr("Der Wecker klingelt auf dem Handy der Person, auch lautlos.",
                      "The alarm rings on that person's phone, even on silent.")
                 : unavailableHint)
        }
    }

    /// "Zur Uhrzeit" or "15 Minuten vorher".
    static func label(minutes: Int) -> String {
        minutes == 0 ? tr("Zur Uhrzeit", "At the time") : "\(text(minutes: minutes)) \(tr("vorher", "before"))"
    }

    /// "60 Minuten", "2 Stunden", "1 Stunde 30 Minuten".
    static func text(minutes: Int) -> String {
        let hours = minutes / 60
        let rest = minutes % 60
        let hourText = hours == 1 ? tr("1 Stunde", "1 hour") : "\(hours) \(tr("Stunden", "hours"))"
        if hours == 0 { return "\(rest) \(tr("Minuten", "minutes"))" }
        if rest == 0 { return minutes == 60 ? tr("60 Minuten", "60 minutes") : hourText }
        return "\(hourText) \(rest) \(tr("Minuten", "minutes"))"
    }
}

/// The lines of the alarm, for a section that holds other things too.
struct AlarmRows: View {
    @Binding var minutes: Int?
    let available: Bool
    /// Why it cannot be switched on, below its name.
    var hint: String?
    /// The small sign in front of the name, if its neighbours have one.
    var systemImage: String?
    @State private var blocked = AlarmScheduler.status().needsSettingsHint

    /// Names the line with the minutes, for a form that wants to go to it.
    static let minutesRow = "alarm-minutes-row"

    private var isOn: Binding<Bool> {
        Binding(
            get: { available && minutes != nil },
            set: { minutes = $0 ? (minutes ?? AlarmFields.defaultMinutes) : nil }
        )
    }

    var body: some View {
        if blocked {
            VStack(alignment: .leading, spacing: 8) {
                Text(AlarmFields.settingsHint)
                    .font(.app(.detail))
                    .foregroundStyle(Theme.pickupOpen)
                Button(tr("iOS-Einstellungen öffnen", "Open iOS Settings")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                .accessibilityIdentifier("alarm-open-settings")
            }
            .accessibilityIdentifier("alarm-settings-hint")
        }
        Toggle(isOn: isOn) {
            if let systemImage {
                FormLineLabel(title: tr("Wecker", "Alarm"), systemImage: systemImage, hint: hint)
            } else {
                Text(tr("Wecker", "Alarm"))
            }
        }
        .disabled(!available)
        .accessibilityIdentifier("alarm-toggle")
        if available, let current = minutes {
            Stepper(value: Binding(get: { current }, set: { minutes = $0 }), in: AlarmFields.range, step: 5) {
                Text(AlarmFields.label(minutes: current))
            }
            .accessibilityIdentifier("alarm-minutes")
            .id(Self.minutesRow)
        }
    }
}
