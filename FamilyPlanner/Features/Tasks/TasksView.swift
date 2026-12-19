import SwiftUI

/// Tasks in "Neu" (nobody has them yet) and "Läuft" (a person has them), with "Fertig" folded below. Choosing a
/// person for a new task starts it.
struct TasksView: View {
    @ObservedObject var model: TasksViewModel
    @State private var editor: TaskEditorTarget?
    @State private var deleting: TaskItem?
    @State private var assigning: TaskItem?
    @State private var members: [Member] = []
    @State private var swipeClaim = SwipeClaim()
    @State private var showsArchive = false
    @State private var showsDone = false
    @State private var folding = LaneFolding()

    /// From this many running tasks on, the cards shrink to slim rows so that more fit on the screen.
    static let compactFrom = 8

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Aufgaben")
                    .font(Theme.display(36))
                    .foregroundStyle(Theme.text)

                if let message = model.errorMessage {
                    ErrorBanner(message: message)
                }

                newSection
                runningSection
                doneSection
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 110)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .refreshable { await model.load() }
        .task { await model.load() }
        .task { members = await model.members() }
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
        .sheet(item: $assigning) { task in
            AssignTaskSheet(
                task: task, members: members,
                onPick: { member in
                    assigning = nil
                    Task { _ = await model.assign(task.id, to: member.id) }
                },
                onEdit: {
                    assigning = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { editor = TaskEditorTarget(task: task) }
                }
            )
        }
        .sheet(isPresented: $showsArchive) {
            ArchivedTasksView(model: model)
        }
    }

    // MARK: Neu

    private var newSection: some View {
        let tasks = model.board.newTasks
        return VStack(alignment: .leading, spacing: 10) {
            SectionLabel(title: "Neu", count: tasks.count)
            if tasks.isEmpty {
                if !model.isLoading {
                    Text(EmptyTexts.noNewTasks)
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.muted)
                }
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(tasks) { task in
                            NewTaskTile(task: task) { assigning = task }
                                .contextMenu {
                                    Button("Bearbeiten") { editor = TaskEditorTarget(task: task) }
                                    Button("Löschen", role: .destructive) { deleting = task }
                                }
                        }
                    }
                }
                .scrollIndicators(.hidden)
                Text("Antippen und eine Person wählen: die Aufgabe läuft dann bei ihr.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
            }
        }
    }

    // MARK: Läuft

    private var runningSection: some View {
        let lanes = model.runningLanes
        let total = lanes.reduce(0) { $0 + $1.tasks.count }
        return VStack(alignment: .leading, spacing: 12) {
            SectionLabel(title: "Läuft", count: total)
            if lanes.isEmpty {
                if !model.isLoading {
                    Text(EmptyTexts.noRunningTasks)
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.muted)
                }
            }
            ForEach(lanes) { lane in
                laneView(lane, compact: total >= Self.compactFrom)
            }
        }
    }

    private func laneView(_ lane: PersonLane, compact: Bool) -> some View {
        let folded = folding.isCollapsed(lane.name)
        return VStack(alignment: .leading, spacing: 8) {
            Button { folding.toggle(lane.name) } label: {
                HStack(spacing: 8) {
                    AssigneeBadge(assignee: lane.name)
                    Text(lane.name)
                        .font(Theme.display(18))
                        .foregroundStyle(Theme.text)
                    if lane.name == model.myName {
                        Text("· du").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.muted)
                    }
                    Text("\(lane.tasks.count) laufen")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                    Spacer()
                    Image(systemName: folded ? "chevron.right" : "chevron.down")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .frame(width: 44, height: 44)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(lane.name), \(folded ? "ausklappen" : "einklappen")")
            .accessibilityIdentifier("lane-\(lane.name)")
            if !folded {
                ForEach(lane.tasks) { task in
                    entry(task, compact: compact, actionTitle: "Erledigt") { Task { await model.complete(task.id) } }
                }
            }
        }
    }

    // MARK: Fertig

    private var doneSection: some View {
        let done = model.board.tasks(in: .done)
        return VStack(alignment: .leading, spacing: 12) {
            Button { showsDone.toggle() } label: {
                HStack {
                    Text("Fertig").font(.system(size: 14, weight: .semibold))
                    Spacer()
                    Text("\(done.count) erledigt").font(.system(size: 14))
                    Image(systemName: showsDone ? "chevron.down" : "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundStyle(Theme.muted)
                .padding(.horizontal, 20)
                .frame(minHeight: 48)
                .background(Theme.surfaceAlt, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("status-Fertig")
            if showsDone {
                if done.isEmpty {
                    Text(EmptyTexts.noTasks(in: .done))
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, minHeight: 60)
                } else {
                    quietButton("Alle archivieren", id: "archive-all") { Task { await model.archiveDone() } }
                    ForEach(done) { task in
                        entry(task, compact: done.count >= Self.compactFrom, actionTitle: "Wieder öffnen") {
                            Task { await model.advance(task.id) }
                        }
                    }
                }
                if !model.board.archivedTasks.isEmpty {
                    quietButton("Archiv (\(model.board.archivedTasks.count))", id: "open-archive") {
                        showsArchive = true
                    }
                }
            }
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
    private func entry(
        _ task: TaskItem, compact: Bool, actionTitle: String, action: @escaping () -> Void
    ) -> some View {
        Group {
            if compact {
                CompactTaskRow(task: task, actionTitle: actionTitle, advance: action)
            } else {
                TaskCard(task: task, actionTitle: actionTitle, advance: action)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { editor = TaskEditorTarget(task: task) }
        .swipeToDelete(claim: swipeClaim, onDelete: { deleting = task })
        .contextMenu {
            Button("Bearbeiten") { editor = TaskEditorTarget(task: task) }
            Button("Löschen", role: .destructive) { deleting = task }
        }
    }
}

private struct SectionLabel: View {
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
private struct NewTaskTile: View {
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

private struct TaskCard: View {
    let task: TaskItem
    let actionTitle: String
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
