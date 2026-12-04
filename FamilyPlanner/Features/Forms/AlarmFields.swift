import SwiftUI

/// The "Wecker" part of a form: a switch and, when it is on, how many minutes before the time it rings.
/// `available` is false while there is nothing to ring for (nobody, or a person without a phone, is entered, or
/// the time is missing); the switch is then off and says why.
struct AlarmFields: View {
    /// The lead time; nil means the alarm is off.
    @Binding var minutes: Int?
    let available: Bool
    let unavailableHint: String

    static let defaultMinutes = 60
    /// 0 means: rings at the time itself.
    static let range = 0...1440

    /// True if the person entered has an account, and so a phone that can ring (children have none).
    static func ringsFor(_ memberId: String?) -> Bool {
        memberId != nil && Member.personId(from: memberId) == nil
    }

    private var isOn: Binding<Bool> {
        Binding(
            get: { available && minutes != nil },
            set: { minutes = $0 ? (minutes ?? Self.defaultMinutes) : nil }
        )
    }

    var body: some View {
        Section {
            Toggle("Wecker", isOn: isOn)
                .disabled(!available)
                .accessibilityIdentifier("alarm-toggle")
            if available, let current = minutes {
                Stepper(value: Binding(get: { current }, set: { minutes = $0 }), in: Self.range, step: 5) {
                    Text(Self.label(minutes: current))
                }
                .accessibilityIdentifier("alarm-minutes")
            }
        } footer: {
            Text(available
                 ? "Der Wecker klingelt auf dem Handy der Person, auch lautlos."
                 : unavailableHint)
        }
    }

    /// "Zur Uhrzeit" or "15 Minuten vorher".
    static func label(minutes: Int) -> String {
        minutes == 0 ? "Zur Uhrzeit" : "\(text(minutes: minutes)) vorher"
    }

    /// "60 Minuten", "2 Stunden", "1 Stunde 30 Minuten".
    static func text(minutes: Int) -> String {
        let hours = minutes / 60
        let rest = minutes % 60
        let hourText = hours == 1 ? "1 Stunde" : "\(hours) Stunden"
        if hours == 0 { return "\(rest) Minuten" }
        if rest == 0 { return minutes == 60 ? "60 Minuten" : hourText }
        return "\(hourText) \(rest) Minuten"
    }
}
