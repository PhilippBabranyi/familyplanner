import SwiftUI

/// Tasks in "Neu" (nobody has them yet) and "Läuft" (a person has them), with "Fertig" folded below. Choosing a
/// person for a new task starts it.
struct TasksView: View {
    @ObservedObject var model: TasksViewModel
    @State private var editor: TaskEditorTarget?
    @State private var deleting: TaskItem?
    @State private var assigning: TaskItem?
    @State private var members: [Member] = []
    @State private var showsArchive = false
    @State private var showsDone = false
    @State private var folding = LaneFolding()

    /// From this many running tasks on, the cards shrink to slim rows so that more fit on the screen.
    static let compactFrom = 8

    var body: some View {
        List {
            VStack(alignment: .leading, spacing: 20) {
                Text("Aufgaben")
                    .font(Theme.display(36))
                    .foregroundStyle(Theme.text)
                if let message = model.errorMessage {
                    ErrorBanner(message: message)
                }
            }
            .listCard(top: 24)
            newSection
            runningSection
            doneSection
            listEnd()
        }
        .screenList(spacing: 8)
        .accessibilityIdentifier("screen-tasks")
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

    @ViewBuilder
    private var newSection: some View {
        let tasks = model.board.newTasks
        SectionLabel(title: "Neu", count: tasks.count).listCard(top: 8)
        if tasks.isEmpty {
            if model.hasLoaded {
                Text(EmptyTexts.noNewTasks)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.muted)
                    .listCard()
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
            .listCard()
            Text("Antippen und eine Person wählen: die Aufgabe läuft dann bei ihr.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.muted)
                .listCard()
        }
    }

    // MARK: Läuft

    @ViewBuilder
    private var runningSection: some View {
        let lanes = model.runningLanes
        let total = lanes.reduce(0) { $0 + $1.tasks.count }
        SectionLabel(title: "Läuft", count: total).listCard(top: 12)
        if lanes.isEmpty, model.hasLoaded {
            Text(EmptyTexts.noRunningTasks)
                .font(.system(size: 15))
                .foregroundStyle(Theme.muted)
                .listCard()
        }
        ForEach(lanes) { lane in
            laneHeader(lane).listCard(top: 4)
            if !folding.isCollapsed(lane.name) {
                ForEach(lane.tasks) { task in
                    entry(task, compact: total >= Self.compactFrom, actionTitle: "Erledigt") {
                        Task { await model.complete(task.id) }
                    }
                }
            }
        }
    }

    private func laneHeader(_ lane: PersonLane) -> some View {
        let folded = folding.isCollapsed(lane.name)
        return Button { folding.toggle(lane.name) } label: {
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
    }

    // MARK: Fertig

    @ViewBuilder
    private var doneSection: some View {
        let done = model.board.tasks(in: .done)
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
        .listCard(top: 12)
        if showsDone {
            if done.isEmpty {
                Text(EmptyTexts.noTasks(in: .done))
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, minHeight: 60)
                    .listCard()
            } else {
                quietButton("Alle archivieren", id: "archive-all") { Task { await model.archiveDone() } }
                    .listCard()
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
                .listCard()
            }
        }
    }

    private func quietButton(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity, minHeight: 44)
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
        // The buttons inside the card (Erledigt) stay reachable on their own, next to the tap that opens the task.
        .accessibilityElement(children: .contain)
        .contentShape(Rectangle())
        .onTapGesture { editor = TaskEditorTarget(task: task) }
        .listCard()
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            SwipeDeleteAction { deleting = task }
        }
        .contextMenu {
            Button("Bearbeiten") { editor = TaskEditorTarget(task: task) }
            Button("Löschen", role: .destructive) { deleting = task }
        }
    }
}
