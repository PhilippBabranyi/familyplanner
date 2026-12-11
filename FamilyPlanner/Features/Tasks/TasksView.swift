import SwiftUI

/// Tasks in three states. Tapping a card's button moves it to the next state.
struct TasksView: View {
    @ObservedObject var model: TasksViewModel
    @State private var filter: TaskStatus = .open
    @State private var person: TaskFilter = .everyone
    @State private var editor: TaskEditorTarget?
    @State private var deleting: TaskItem?
    @State private var swipeClaim = SwipeClaim()
    @State private var showsArchive = false

    /// From this many tasks in the list on, the cards shrink to slim rows so that more fit on the screen.
    static let compactFrom = 8

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Aufgaben")
                    .font(Theme.display(36))
                    .foregroundStyle(Theme.text)

                if let message = model.errorMessage {
                    ErrorBanner(message: message)
                }

                statusPicker
                personFilter

                let shown = model.board.tasks(in: filter, matching: activePerson)
                if filter == .done && !shown.isEmpty {
                    quietButton("Alle archivieren", id: "archive-all") { Task { await model.archiveDone() } }
                }

                ForEach(shown) { task in
                    taskEntry(task, compact: shown.count >= Self.compactFrom)
                        .contentShape(Rectangle())
                        .onTapGesture { editor = TaskEditorTarget(task: task) }
                        .swipeToDelete(claim: swipeClaim, onDelete: { deleting = task })
                        .contextMenu {
                            Button("Bearbeiten") { editor = TaskEditorTarget(task: task) }
                            Button("Löschen", role: .destructive) { deleting = task }
                        }
                }

                if model.board.tasks(in: filter, matching: activePerson).isEmpty && !model.isLoading {
                    Text(EmptyTexts.noTasks(in: filter))
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, minHeight: 90)
                }
                if filter == .done && !model.board.archivedTasks.isEmpty {
                    quietButton("Archiv (\(model.board.archivedTasks.count))", id: "open-archive") {
                        showsArchive = true
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 110)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .refreshable { await model.load() }
        .task { await model.load() }
        .addButton(identifier: "add-task") { editor = TaskEditorTarget(task: nil) }
        .confirmDelete(
            $deleting,
            title: "Aufgabe löschen?",
            name: { $0.title },
            onDelete: { task in Task { _ = await model.delete(id: task.id) } }
        )
        .undoBar(
            model.undoOffer,
            onUndo: { Task { _ = await model.undoDelete() } },
            onDismiss: { model.dismissUndo() }
        )
        .sheet(item: $editor) { target in
            TaskFormSheet(model: model, target: target)
        }
        .sheet(isPresented: $showsArchive) {
            ArchivedTasksView(model: model)
        }
    }

    private func quietButton(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier(id)
    }

    @ViewBuilder
    private func taskEntry(_ task: TaskItem, compact: Bool) -> some View {
        if compact {
            CompactTaskRow(task: task) { Task { await model.advance(task.id) } }
        } else {
            TaskCard(task: task) { Task { await model.advance(task.id) } }
        }
    }

    /// The chosen person, or everyone if that person has no listed task any more.
    private var activePerson: TaskFilter {
        model.board.filters.contains(person) ? person : .everyone
    }

    /// A quiet row of chips; only shown when there is more than one person to choose from.
    @ViewBuilder
    private var personFilter: some View {
        let options = model.board.filters
        if options.count > 2 {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(options, id: \.self) { option in
                        let isSelected = option == activePerson
                        Button { person = option } label: {
                            Text(option.title)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(isSelected ? Theme.surface : Theme.muted)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 36)
                                .background(isSelected ? Theme.accent : Theme.surfaceAlt, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("person-\(option.title)")
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private var statusPicker: some View {
        HStack(spacing: 4) {
            ForEach(TaskStatus.allCases, id: \.self) { status in
                let isSelected = status == filter
                Button {
                    filter = status
                } label: {
                    Text("\(status.title) (\(model.board.count(in: status, matching: activePerson)))")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(isSelected ? Theme.text : Theme.muted)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(isSelected ? Theme.surface : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("status-\(status.title)")
            }
        }
        .padding(5)
        .background(Theme.surfaceAlt, in: Capsule())
    }
}

private struct TaskCard: View {
    let task: TaskItem
    let advance: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(task.title)
                .font(Theme.display(21))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !task.note.isEmpty {
                Text(task.note)
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.muted)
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
                    Text(task.status.actionTitle)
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
        task.assignee ?? "Keiner zuständig"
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
