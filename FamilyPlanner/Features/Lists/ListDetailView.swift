import SwiftUI

/// The items of one list: tap to tick, long press to delete, "+" to add.
struct ListDetailView: View {
    @ObservedObject var model: ListsViewModel
    let list: CustomList
    let close: () -> Void
    @State private var target: ListItemTarget?
    @State private var deleting: CustomListItem?
    @State private var askToMakeTasks = false
    @State private var folding = ListFolding()
    @State private var editMode: EditMode = .inactive
    @State private var moving: CustomListItem?

    /// A native list scrolls and swipes the way the system does; a hand-made swipe gesture once got in the way of
    /// scrolling.
    var body: some View {
        List {
            header.listCard(top: 24)
            ForEach(model.content.openSections) { section in
                sectionHeader(
                    section.title, id: "list-section-\(section.title)", count: section.items.count,
                    folded: folding.isCollapsed(section.title)
                ) { folding.toggle(section.title) }
                .listCard()
                if !folding.isCollapsed(section.title) {
                    ForEach(section.items) { item in itemRow(item) }
                        .onMove { offsets, destination in
                            Task { await model.reorder(section: section.title, from: offsets, to: destination) }
                        }
                }
            }
            if !model.content.doneItems.isEmpty {
                sectionHeader(
                    list.kind.doneTitle, id: "list-done-header", count: model.content.doneItems.count,
                    folded: !folding.showsDone
                ) { folding.toggleDone() }
                .listCard(top: 6)
                if folding.showsDone {
                    ForEach(model.content.doneItems) { item in itemRow(item) }
                }
            }
            listEnd()
        }
        .screenList()
        .environment(\.editMode, $editMode)
        .refreshable { await model.open(list) }
        .task { await model.open(list) }
        .sheet(item: $target) { target in
            ListItemForm(
                existing: target.item, sections: model.content.sectionTitles(for: list.kind), members: model.members
            ) { draft in
                if let item = target.item { return await model.update(item, with: draft) }
                return await model.add(draft, to: list)
            }
        }
        .confirmationDialog(
            "Als Aufgaben übernehmen?", isPresented: $askToMakeTasks, titleVisibility: .visible
        ) {
            Button("Aufgaben anlegen") { Task { await model.makeTasks() } }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Aus \(model.content.openTaskDrafts.count) offenen Einträgen werden Aufgaben, die Liste bleibt.")
        }
        .confirmationDialog(
            "Verschieben nach", isPresented: Binding(get: { moving != nil }, set: { if !$0 { moving = nil } }),
            titleVisibility: .visible, presenting: moving
        ) { item in
            ForEach(moveTargets(for: item), id: \.self) { title in
                Button(title) { Task { await model.move(item, toSection: title) } }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: { item in
            Text(item.name)
        }
        .sheet(isPresented: Binding(get: { model.sortProposal != nil }, set: { if !$0 { model.discardSort() } })) {
            if let proposal = model.sortProposal {
                ListSortSheet(
                    sections: model.content.previewSections(for: proposal),
                    mergeCount: model.content.removedIds(by: proposal).count,
                    apply: { Task { await model.applySort() } },
                    cancel: { model.discardSort() }
                )
            }
        }
        .confirmDelete(
            $deleting, title: "Eintrag löschen?", name: { $0.name },
            onDelete: { item in Task { await model.remove(item) } }
        )
    }

    /// The headings an item can go to: the ones in use, the ones the kind of list suggests, and "Allgemein".
    private func moveTargets(for item: CustomListItem) -> [String] {
        var titles = model.content.sectionTitles(for: list.kind)
        if !item.section.isEmpty { titles.insert(CustomListContent.generalTitle, at: 0) }
        return titles.filter { $0 != item.section }
    }

    private var reorderButton: some View {
        Button {
            withAnimation { editMode = editMode == .active ? .inactive : .active }
        } label: {
            Label(editMode == .active ? "Fertig" : "Reihenfolge ändern", systemImage: "arrow.up.arrow.down")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Theme.surface, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("list-reorder")
    }

    private var sortButton: some View {
        Button {
            Task { await model.proposeSort(for: list) }
        } label: {
            Label(model.isSorting ? "Sortiere …" : "Sortieren", systemImage: "sparkles")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Theme.surface, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(model.isSorting)
        .accessibilityIdentifier("list-sort")
    }

    private func itemRow(_ item: CustomListItem) -> some View {
        ListItemRow(
            item: item, assignee: assigneeName(item),
            toggle: { Task { await model.toggle(item) } },
            edit: { target = ListItemTarget(item: item) }
        )
        .listCard()
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            SwipeDeleteAction { deleting = item }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button { moving = item } label: { Label("Verschieben", systemImage: "arrow.right.circle") }
                .tint(Theme.accent)
        }
        .contextMenu {
            Button("Bearbeiten", systemImage: "pencil") { target = ListItemTarget(item: item) }
            Button("Verschieben", systemImage: "arrow.right.circle") { moving = item }
            Button("Löschen", systemImage: "trash", role: .destructive) { deleting = item }
        }
    }

    /// A heading with the number of items; a tap folds it.
    private func sectionHeader(
        _ title: String, id: String, count: Int, folded: Bool, toggle: @escaping () -> Void
    ) -> some View {
        Button(action: toggle) {
            HStack(spacing: 6) {
                Text(title.uppercased())
                    .font(.system(size: 12, weight: .bold))
                    .tracking(1.2)
                Text("· \(count)")
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Image(systemName: folded ? "chevron.right" : "chevron.down")
                    .font(.system(size: 12, weight: .bold))
            }
            .foregroundStyle(Theme.muted)
            .padding(.horizontal, 8)
            .frame(minHeight: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityLabel("\(title), \(count), \(folded ? "ausklappen" : "einklappen")")
    }

    private var header: some View {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center) {
                    Button(action: close) {
                        Label("Listen", systemImage: "chevron.left")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("list-back")
                    Spacer()
                    if let progress = model.content.progressText(for: list.kind) {
                        Text(progress)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.text)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(Theme.sage, in: Capsule())
                            .accessibilityIdentifier("list-progress")
                    }
                }
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: list.kind.systemImage)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .accessibilityHidden(true)
                    // A long name breaks into two lines or shrinks a little, it never pushes anything out.
                    Text(list.name)
                        .font(Theme.display(32))
                        .foregroundStyle(Theme.text)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                if let message = model.errorMessage {
                    ErrorBanner(message: message)
                }
                if let notice = model.notice {
                    Text(notice)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Theme.sage, in: Capsule())
                        .accessibilityIdentifier("list-notice")
                }
                addButton
                if model.content.items.count > 1 {
                    reorderButton
                    sortButton
                }
                if !model.content.openTaskDrafts.isEmpty {
                    makeTasksButton
                }
                if model.content.items.isEmpty {
                    Text("Noch keine Einträge.")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, minHeight: 90)
                        .accessibilityIdentifier("list-empty")
                }
            }
    }

    private var addButton: some View {
        Button {
            target = ListItemTarget(item: nil)
        } label: {
            Label("Eintrag hinzufügen", systemImage: "plus")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.surface)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Theme.accent, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("list-add-item")
    }

    private var makeTasksButton: some View {
        Button {
            askToMakeTasks = true
        } label: {
            Label("Als Aufgaben übernehmen", systemImage: "checklist")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Theme.surface, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("list-make-tasks")
    }

    private func assigneeName(_ item: CustomListItem) -> String? {
        guard let id = item.assigneeId else { return nil }
        return model.members.first { $0.id == id }?.name
    }
}

private struct ListItemRow: View {
    let item: CustomListItem
    let assignee: String?
    let toggle: () -> Void
    let edit: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: toggle) {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 26))
                    .foregroundStyle(item.isDone ? Theme.accent : Theme.seed)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.isDone ? "Als offen markieren" : "Abhaken")
            .accessibilityIdentifier("list-tick-\(item.id)")
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                        .font(.system(size: 15))
                        .strikethrough(item.isDone)
                        .foregroundStyle(item.isDone ? Theme.muted : Theme.text)
                    if !item.note.isEmpty {
                        Text(item.note)
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.muted)
                    }
                }
                Spacer()
                if let assignee {
                    AssigneeBadge(assignee: assignee)
                }
                if !item.quantity.isEmpty {
                    Text(item.quantity)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: edit)
        }
        .padding(.leading, 8)
        .padding(.trailing, 16)
        .padding(.vertical, 4)
        .frame(minHeight: 52)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .accessibilityIdentifier("list-item-\(item.id)")
    }
}
