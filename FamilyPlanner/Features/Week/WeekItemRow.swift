import SwiftUI

/// Formats cents as euros, e.g. 4000 -> "40 €".
func formattedEuros(cents: Int) -> String {
    cents % 100 == 0 ? "\(cents / 100) €" : String(format: "%.2f €", Double(cents) / 100)
}

struct WeekItemRow: View {
    let item: WeekItem
    /// The weather at the place of the appointment, if it has a place and the forecast is there.
    var placeWeather: DayWeather?
    /// True for an appointment that is over: it is shown greyed out.
    var isPast = false

    var body: some View {
        HStack(spacing: 12) {
            leading

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(item.title)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(item.isDone || item.cancelled ? Theme.muted : Theme.text)
                        .strikethrough(item.isDone || item.cancelled)
                    if item.ringsAlarm, !item.cancelled { AlarmBadge() }
                }
                if let place = item.place {
                    Label(place, systemImage: "mappin.and.ellipse")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                        .accessibilityIdentifier("item-place-label")
                }
                if let weather = placeWeather {
                    Text(Self.placeHint(weather, at: item.time))
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                        .accessibilityIdentifier("item-place-weather")
                }
                if let note = item.note {
                    Text(note)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                }
                if item.cancelled {
                    Text("Ausgefallen")
                        .font(.system(size: 11, weight: .bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                        .background(Theme.muted.opacity(0.18), in: Capsule())
                        .foregroundStyle(Theme.muted)
                } else if let label = tagLabel {
                    Text(label.text)
                        .font(.system(size: 11, weight: .bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                        .background(label.color, in: Capsule())
                        .foregroundStyle(Theme.text)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            AssigneeBadge(assignee: item.assignee)
        }
        .padding(.leading, 18)
        .padding(.trailing, 14)
        .padding(.vertical, 10)
        .frame(minHeight: 60)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .shadow(color: Theme.shadow.opacity(0.5), radius: 5, x: 0, y: 2)
        .opacity(item.cancelled ? 0.6 : (isPast ? 0.5 : 1))
    }

    /// What the weather at the place means for the appointment.
    static func placeHint(_ weather: DayWeather, at time: TimeOfDay) -> String {
        weather.rains(around: time)
            ? "☔ Regen zur Terminzeit"
            : "\(weather.range), kein Regen"
    }

    /// The time, or for a task a check mark (with the time if it has one).
    @ViewBuilder
    private var leading: some View {
        if item.taskId != nil {
            VStack(spacing: 2) {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "checkmark.circle")
                    .font(.system(size: 18))
                    .foregroundStyle(item.isDone ? Theme.accent : Theme.muted)
                if item.hasTime {
                    Text(item.time.description)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }
            }
            .frame(width: 48, alignment: .leading)
            .accessibilityLabel(item.isDone ? "Aufgabe, erledigt" : "Aufgabe")
        } else {
            Text(item.time.description)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .frame(width: 48, alignment: .leading)
        }
    }

    private var tagLabel: (text: String, color: Color)? {
        switch item.tag {
        case .homeAssistant?:
            return ("Home Assistant", Theme.sage)
        case let .cash(cents)?:
            return ("Bargeld \(formattedEuros(cents: cents))", Theme.butter)
        case nil:
            return nil
        }
    }
}
