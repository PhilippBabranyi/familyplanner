import SwiftUI

// What every form is made of, so that they all look and behave alike.

/// The first line of a form: what it is about, in large letters.
struct FormTitleField: View {
    let prompt: String
    @Binding var text: String
    let identifier: String

    var body: some View {
        TextField(prompt, text: $text)
            .font(.app(.heading, .semibold))
            .submitLabel(.done)
            .accessibilityIdentifier(identifier)
    }
}

/// The people of the family for one tap each, and in front of them the word for "nobody in particular".
struct PersonChips: View {
    let noneTitle: String
    let members: [Member]
    @Binding var selection: String?
    /// "task" gives "task-for-none" and "task-for-Alex".
    let identifier: String

    var body: some View {
        FlowLayout {
            ChoiceChip(title: noneTitle, isOn: selection == nil, identifier: "\(identifier)-for-none") {
                selection = nil
            }
            ForEach(members) { member in
                ChoiceChip(
                    title: member.name, isPerson: true, isOn: selection == member.id,
                    identifier: "\(identifier)-for-\(member.name)"
                ) { selection = member.id }
            }
        }
    }
}

/// The seven weekdays; any number of them can be on.
struct WeekdayChips: View {
    @Binding var selection: Set<Weekday>
    /// "weekday" gives "weekday-Mo".
    let identifier: String

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Weekday.allCases) { day in
                let isOn = selection.contains(day)
                Button {
                    if isOn { selection.remove(day) } else { selection.insert(day) }
                } label: {
                    Text(day.shortName)
                        .font(.app(.small, .semibold))
                        .foregroundStyle(isOn ? Theme.surface : Theme.text)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(isOn ? Theme.accent : Theme.surfaceAlt, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(day.longName)
                .accessibilityAddTraits(isOn ? .isSelected : [])
                .accessibilityIdentifier("\(identifier)-\(day.shortName)")
            }
        }
    }
}

extension ScrollViewProxy {
    /// What a switch of a form brings appears below it, and that may be below the screen.
    @MainActor
    func show(_ row: String) {
        Task {
            // The line has to be there before one can go to it.
            try? await Task.sleep(for: .milliseconds(100))
            withAnimation { scrollTo(row, anchor: .center) }
        }
    }
}
