import SwiftUI

/// A slim version of the task card, used when the list gets long. Shows the same information in one row.
struct CompactTaskRow: View {
    let task: TaskItem
    let actionTitle: String
    let advance: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(AssigneePalette.color(for: task.assignee))
                .overlay { Circle().strokeBorder(task.assignee == nil ? Color.orange : Color.clear, lineWidth: 2) }
                .frame(width: 18, height: 18)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(task.title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                    if task.ringsAlarm { AlarmBadge() }
                }
                Text(detailText)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                if !task.note.isEmpty {
                    Text(task.note)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            Button(action: advance) {
                Text(actionTitle)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.surface)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .background(Theme.accent, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("advance-\(task.id)")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 4)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var detailText: String {
        let person = task.assignee ?? "Keiner zuständig"
        return "\(person) · \(task.due)" + (task.dueTime.map { " \($0) Uhr" } ?? "")
    }
}
