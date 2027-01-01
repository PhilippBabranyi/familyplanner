import SwiftUI

/// All tasks as lines: first the ones nobody has yet ("Wer macht das?"), then the ones of each person, what is late or
/// due first at the top, and the finished ones folded below. Choosing a person for a new task puts it on their list.
struct TasksView: View {
    @ObservedObject var model: TasksViewModel
    /// `yyyy-MM-dd`
    let today: String
    @State private var editor: TaskEditorTarget?
    @State private var members: [Member] = []
    @State private var showsArchive = false
    @State private var showsDone = false
    @State private var folding = LaneFolding()
    /// The new tasks that are being given to somebody just now.
    @State private var assigning: Set<String> = []

    var body: some View {
        List {
            VStack(alignment: .leading, spacing: 20) {
                PageTitle(tr("Aufgaben", "Tasks"))
                if let message = model.errorMessage {
                    ErrorBanner(message: message)
                }
            }
            .listCard()
            if model.hasLoaded, model.board.newTasks.isEmpty, model.runningLanes.isEmpty {
                Text(EmptyTexts.noOpenTasks)
                    .font(.app(.detail))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, minHeight: 90)
                    .accessibilityIdentifier("tasks-empty")
                    .listCard()
            }
            newSection
            ForEach(model.runningLanes) { lane in section(of: lane) }
            doneSection
            listEnd()
        }
        .screenList(spacing: 0)
        .accessibilityIdentifier("screen-tasks")
        .refreshable { await model.load() }
        .task { await model.load() }
        .task { members = await model.members() }
        .sheet(item: $editor) {
            TaskFormSheet(model: model, target: $0, today: FormDates.date(fromISO: today) ?? Date())
        }
        .sheet(isPresented: $showsArchive) { ArchivedTasksView(model: model, today: today) }
    }

    // MARK: Nobody has them yet

    @ViewBuilder
    private var newSection: some View {
        let tasks = model.board.newTasks
        if !tasks.isEmpty {
            HStack(alignment: .firstTextBaseline) {
                Text(tr("Wer macht das?", "Who will do it?"))
                    .font(.app(.heading, .semibold))
                    .foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(tasks.count) \(tr("neu", "new"))")
                    .font(.app(.detail))
                    .foregroundStyle(Theme.muted)
            }
            .groupHeading()
            .listCard()
            let people = TaskPeople(members)
            ForEach(tasks) { task in
                line(task, in: tasks, look: newLook(task)) {
                    TaskPeopleButtons(people: people, taskId: task.id, isSaving: assigning.contains(task.id)) {
                        assign(task, to: $0)
                    }
                }
            }
        }
    }

    private func newLook(_ task: TaskItem) -> EntryLook {
        var look = EntryLook(task, today: today)
        look.startsAtEdge = true
        return look
    }

    private func assign(_ task: TaskItem, to member: Member) {
        guard assigning.insert(task.id).inserted else { return }
        Task {
            if await model.assign(task.id, to: member.id) { Haptics.saved() }
            assigning.remove(task.id)
        }
    }

    // MARK: Somebody has them

    @ViewBuilder
    private func section(of lane: PersonLane) -> some View {
        let isFolded = folding.isCollapsed(lane.name)
        let foldHint = isFolded ? tr("ausklappen", "expand") : tr("einklappen", "collapse")
        Button { folding.toggle(lane.name) } label: {
            HStack(spacing: 8) {
                AssigneeBadge(assignee: lane.name)
                Text(lane.name)
                    .font(.app(.heading, .semibold))
                    .foregroundStyle(Theme.text)
                if lane.name == model.myName {
                    Text(tr("(du)", "(you)")).font(.app(.detail)).foregroundStyle(Theme.muted)
                }
                Spacer()
                Text("\(lane.tasks.count) \(tr("offen", "open"))").font(.app(.detail)).foregroundStyle(Theme.muted)
                Image(systemName: isFolded ? "chevron.right" : "chevron.down")
                    .font(.app(.small, .bold))
                    .foregroundStyle(Theme.muted)
                    .frame(width: 16)
            }
            .groupHeading()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(lane.name), \(lane.tasks.count) \(tr("offen", "open")), \(foldHint)")
        .accessibilityIdentifier("lane-\(lane.name)")
        .listCard()
        if !isFolded {
            ForEach(lane.tasks) { task in
                line(task, in: lane.tasks, look: EntryLook(task, today: today), tick: {
                    Task { await model.complete(task.id) }
                }, accessory: { EmptyView() })
            }
        }
    }

    // MARK: Finished

    @ViewBuilder
    private var doneSection: some View {
        let done = model.board.tasks(in: .done)
        FoldHeader(title: tr("Fertig", "Done"), id: "status-Fertig", count: done.count, folded: !showsDone) {
            showsDone.toggle()
        }
            .listCard(top: Space.belowHeading)
        if showsDone {
            ForEach(done) { task in
                line(task, in: done, look: EntryLook(task, today: today, showsPerson: true), tick: {
                    Task { _ = await model.reopen(id: task.id) }
                }, accessory: { EmptyView() })
            }
            HStack {
                if !done.isEmpty {
                    quietButton(tr("Alle archivieren", "Archive all"), id: "archive-all") {
                        Task { await model.archiveDone() }
                    }
                }
                if !model.board.archivedTasks.isEmpty {
                    quietButton("\(tr("Archiv", "Archive")) (\(model.board.archivedTasks.count))", id: "open-archive") {
                        showsArchive = true
                    }
                }
                if done.isEmpty, model.board.archivedTasks.isEmpty {
                    Text(EmptyTexts.noTasks(in: .done)).font(.app(.detail)).foregroundStyle(Theme.muted)
                }
            }
            .listCard(top: 4)
        }
    }

    private func quietButton(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.app(.detail, .semibold))
            .foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity, minHeight: 44)
            .buttonStyle(.plain)
            .accessibilityIdentifier(id)
    }

    // MARK: One line

    private func line<Accessory: View>(
        _ task: TaskItem, in card: [TaskItem], look: EntryLook, tick: (() -> Void)? = nil,
        @ViewBuilder accessory: () -> Accessory
    ) -> some View {
        EntryRow(
            look: look, identifier: task.id, tick: tick, open: { editor = TaskEditorTarget(task: task) },
            accessory: accessory
        )
        .cardPiece(
            isFirst: task.id == card.first?.id, isLast: task.id == card.last?.id,
            lineInset: tick == nil ? 0 : EntryRowSize.leading
        )
        .listCard()
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            SwipeDeleteAction { delete(task) }
        }
        .contextMenu {
            Button(tr("Bearbeiten", "Edit"), systemImage: "pencil") { editor = TaskEditorTarget(task: task) }
            Button(tr("Löschen", "Delete"), systemImage: "trash", role: .destructive) { delete(task) }
        }
    }

    private func delete(_ task: TaskItem) {
        Task { _ = await model.delete(id: task.id) }
    }
}

/// "Wer macht das?", answered with one tap in the line of the task.
struct TaskPeopleButtons: View {
    let people: TaskPeople
    let taskId: String
    let isSaving: Bool
    let choose: (Member) -> Void

    var body: some View {
        HStack(spacing: 0) {
            if isSaving {
                ProgressView().tint(Theme.accent).frame(width: 44, height: 44)
            } else {
                ForEach(people.buttons) { member in
                    Button { choose(member) } label: {
                        AssigneeBadge(assignee: member.name)
                            .frame(width: 44, height: 44)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(member.name) \(tr("macht das", "does it"))")
                    .accessibilityIdentifier("assign-\(taskId)-\(member.name)")
                }
                if !people.others.isEmpty { othersMenu }
            }
        }
        // The last circle is on the line of the pictures of the other entries.
        .padding(.trailing, -7)
    }

    private var othersMenu: some View {
        Menu {
            ForEach(people.others) { member in Button(member.name) { choose(member) } }
        } label: {
            Image(systemName: "ellipsis")
                .font(.app(.small, .bold))
                .foregroundStyle(Theme.text)
                .frame(width: 30, height: 30)
                .background(Theme.surfaceAlt, in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .accessibilityLabel(tr("Jemand anderes", "Someone else"))
        .accessibilityIdentifier("assign-\(taskId)-others")
    }
}
