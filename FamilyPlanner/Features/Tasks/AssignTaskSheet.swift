import SwiftUI

/// "Wer macht das?" for a task in "Neu". Choosing a person starts the task; closing the sheet changes nothing.
struct AssignTaskSheet: View {
    let task: TaskItem
    let members: [Member]
    let onPick: (Member) -> Void
    let onEdit: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(task.title)
                .font(Theme.display(24))
                .foregroundStyle(Theme.text)
            Text(task.due + (task.dueTime.map { " \($0) Uhr" } ?? ""))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.text)
            Text("WER MACHT DAS?")
                .font(.system(size: 12, weight: .bold))
                .tracking(1.4)
                .foregroundStyle(Theme.muted)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
                ForEach(members) { member in
                    Button { onPick(member) } label: {
                        HStack(spacing: 10) {
                            AssigneeBadge(assignee: member.name)
                            Text(member.name)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(Theme.text)
                        }
                        .frame(maxWidth: .infinity, minHeight: 64)
                        .background(
                            AssigneePalette.color(for: member.name),
                            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("assign-\(member.name)")
                }
            }
            Text("Mit der Auswahl läuft die Aufgabe sofort und steht auf der Liste dieser Person.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.muted)
            HStack {
                Button("Bearbeiten", action: onEdit)
                    .accessibilityIdentifier("assign-edit")
                Spacer()
                Button("Abbrechen") { dismiss() }
                    .accessibilityIdentifier("assign-cancel")
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Theme.muted)
            .frame(minHeight: 44)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.background)
        .presentationDetents([.medium, .large])
    }
}
