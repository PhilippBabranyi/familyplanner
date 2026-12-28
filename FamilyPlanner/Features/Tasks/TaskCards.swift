import SwiftUI

struct SectionLabel: View {
    let title: String
    let count: Int

    var body: some View {
        HStack(spacing: 8) {
            Text(title.uppercased())
                .font(.system(size: 12, weight: .bold))
                .tracking(1.4)
                .foregroundStyle(Theme.muted)
            Text("\(count)")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Theme.text)
                .frame(minWidth: 22, minHeight: 22)
                .padding(.horizontal, 4)
                .background(Theme.sage.opacity(0.7), in: Capsule())
        }
        .accessibilityElement(children: .combine)
    }
}

/// A small card in "Neu". Tapping it asks who does it.
struct NewTaskTile: View {
    let task: TaskItem
    let tap: () -> Void

    var body: some View {
        Button(action: tap) {
            VStack(alignment: .leading, spacing: 8) {
                Text(task.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                Spacer(minLength: 0)
                HStack {
                    Text(task.due + (task.dueTime.map { " \($0)" } ?? ""))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 24)
                        .background(Theme.background, in: Capsule())
                    Spacer()
                    Circle()
                        .strokeBorder(Theme.muted, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                        .frame(width: 28, height: 28)
                }
            }
            .padding(14)
            .frame(width: 156, height: 112, alignment: .topLeading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Person wählen")
        .accessibilityIdentifier("new-task-\(task.id)")
    }
}

struct TaskCard: View {
    let task: TaskItem
    let actionTitle: String
    let advance: () -> Void

    /// The card has the colour of the person; grey text cannot be read on it.
    static let noteColor = Theme.text

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(task.title)
                .font(Theme.display(21))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !task.note.isEmpty {
                Text(task.note)
                    .font(.system(size: 14))
                    .foregroundStyle(Self.noteColor)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("task-note-\(task.id)")
            }
            HStack {
                Text(detailText)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.text)
                if task.ringsAlarm { AlarmBadge() }
                Spacer()
                Button(action: advance) {
                    Text(actionTitle)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.surface)
                        .padding(.horizontal, 18)
                        .frame(minHeight: 44)
                        .background(Theme.accent, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("advance-\(task.id)")
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(
            AssigneePalette.color(for: task.assignee),
            in: RoundedRectangle(cornerRadius: 30, style: .continuous)
        )
        .overlay {
            if task.assignee == nil {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .strokeBorder(Color.orange.opacity(0.7), lineWidth: 2)
            }
        }
    }

    private var personName: String {
        task.assignee ?? "Niemand"
    }

    /// "Alex · bis 4.12." and, if cash is needed, " · 5 €".
    private var detailText: String {
        let base = "\(personName) · \(task.due)" + (task.dueTime.map { " \($0) Uhr" } ?? "")
        guard let cents = task.cashCents else { return base }
        return "\(base) · \(FormDates.text(fromCents: cents)) €"
    }
}

/// What the task form is opened for: an existing task, or nothing for a new one.
struct TaskEditorTarget: Identifiable {
    let id = UUID()
    let task: TaskItem?
}

/// Loads the family members, then shows the task form.
struct TaskFormSheet: View {
    @ObservedObject var model: TasksViewModel
    let target: TaskEditorTarget
    @State private var members: [Member] = []

    var body: some View {
        TaskFormView(
            existing: target.task,
            members: members,
            onSave: { await model.save($0) },
            onDelete: { await model.delete(id: $0) },
            series: TaskSeriesActions(
                save: { await model.saveSeries($0) },
                load: { await model.loadSeries(id: $0) },
                end: { await model.deleteSeries(id: $0) }
            )
        )
        .task { members = await model.members() }
    }
}
