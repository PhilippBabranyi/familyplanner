import SwiftUI

/// The items of one list. The field at the bottom adds one after the other, the circle ticks off, a tap opens.
struct ListDetailView: View {
    @ObservedObject var model: ListsViewModel
    let list: CustomList
    /// Shows another list: the copy of this one.
    let open: (CustomList) -> Void
    let close: () -> Void
    @State private var target: ListItemTarget?
    @State private var change: ListChange?
    @State private var askToMakeTasks = false
    @State private var folding = ListFolding()
    @State private var editMode: EditMode = .inactive
    @State private var moving: CustomListItem?

    /// A native list scrolls and swipes the way the system does; a hand-made swipe gesture once got in the way of
    /// scrolling.
    var body: some View {
        ScrollViewReader { scroll in
            items
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    QuickField(prompt: prompt, identifier: "list-quick-add") { line in
                        guard let item = await model.quickAdd(line, to: list) else { return false }
                        folding.open(item.section.isEmpty ? CustomListContent.generalTitle : item.section)
                        withAnimation { scroll.scrollTo(item.id, anchor: .center) }
                        return true
                    }
                }
        }
    }

    private var prompt: String {
        list.kind == .shopping
            ? tr("Artikel hinzufügen …", "Add item …")
            : tr("Eintrag hinzufügen …", "Add entry …")
    }

    private var items: some View {
        List {
            header.listCard(top: 8)
            ForEach(model.content.openSections) { section in
                sectionHeader(
                    ListHeading.display(section.title), id: "list-section-\(section.title)", count: section.items.count,
                    folded: folding.isCollapsed(section.title)
                ) { folding.toggle(section.title) }
                .listCard(top: Space.belowHeading)
                if !folding.isCollapsed(section.title) {
                    ForEach(section.items) { item in itemRow(item, in: section.items) }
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
                .listCard(top: Space.belowHeading)
                if folding.showsDone {
                    ForEach(model.content.doneItems) { item in itemRow(item, in: model.content.doneItems) }
                }
            }
        }
        .screenList(spacing: 0)
        .scrollDismissesKeyboard(.interactively)
        .environment(\.editMode, $editMode)
        // On the level of the way back, not next to the name.
        .toolbar {
            ToolbarItem(placement: .principal) { progress }
        }
        .refreshable { await model.reload(list) }
        .task { await model.reload(list) }
        .sheet(item: $target) { target in
            ListItemForm(
                existing: target.item, sections: model.content.sectionTitles(for: list.kind), members: model.members
            ) { draft in
                if let item = target.item { return await model.update(item, with: draft) }
                return await model.add(draft, to: list)
            }
        }
        .confirmationDialog(
            tr("Als Aufgaben übernehmen?", "Turn into tasks?"), isPresented: $askToMakeTasks,
            titleVisibility: .visible
        ) {
            Button(tr("Aufgaben anlegen", "Create tasks")) { Task { await model.makeTasks() } }
            Button(tr("Abbrechen", "Cancel"), role: .cancel) {}
        } message: {
            Text("\(tr("Aus", "From")) \(model.content.openTaskDrafts.count) "
                + tr("offenen Einträgen werden Aufgaben, die Liste bleibt.",
                     "open entries become tasks; the list stays."))
        }
        .confirmationDialog(
            tr("Verschieben nach", "Move to"),
            isPresented: Binding(get: { moving != nil }, set: { if !$0 { moving = nil } }),
            titleVisibility: .visible, presenting: moving
        ) { item in
            ForEach(moveTargets(for: item), id: \.self) { title in
                Button(ListHeading.display(title)) { Task { await model.move(item, toSection: title) } }
            }
            Button(tr("Abbrechen", "Cancel"), role: .cancel) {}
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
        .modifier(ListEditing(model: model, change: $change, open: open, close: close))
    }

    /// The headings an item can go to: the ones in use, the ones the kind of list suggests, and "Allgemein".
    private func moveTargets(for item: CustomListItem) -> [String] {
        var titles = model.content.sectionTitles(for: list.kind)
        if !item.section.isEmpty { titles.insert(CustomListContent.generalTitle, at: 0) }
        return titles.filter { $0 != item.section }
    }

    /// The list as it is now; `list` is how it was when it was opened.
    private var current: CustomList { model.lists.first { $0.id == list.id } ?? list }

    private func itemRow(_ item: CustomListItem, in card: [CustomListItem]) -> some View {
        EntryRow(
            look: EntryLook(
                title: item.name, detail: item.note.nilIfEmpty, person: assigneeName(item),
                amount: item.quantity.nilIfEmpty, showsPerson: assigneeName(item) != nil, isTicked: item.isDone,
                wraps: true
            ),
            identifier: item.id, tick: { Task { await model.toggle(item) } },
            open: { target = ListItemTarget(item: item) }
        )
        .cardPiece(isFirst: item.id == card.first?.id, isLast: item.id == card.last?.id)
        .listCard()
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            SwipeDeleteAction { Task { await model.remove(item) } }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button { moving = item } label: {
                Label(tr("Verschieben", "Move"), systemImage: "arrow.right.circle")
            }
            .tint(Theme.accent)
        }
        .contextMenu {
            Button(tr("Bearbeiten", "Edit"), systemImage: "pencil") { target = ListItemTarget(item: item) }
            Button(tr("Verschieben", "Move"), systemImage: "arrow.right.circle") { moving = item }
            Button(tr("Löschen", "Delete"), systemImage: "trash", role: .destructive) {
                Task { await model.remove(item) }
            }
        }
    }

    /// A heading with the number of items; a tap folds it.
    private func sectionHeader(
        _ title: String, id: String, count: Int, folded: Bool, toggle: @escaping () -> Void
    ) -> some View {
        FoldHeader(title: title, id: id, count: count, folded: folded, toggle: toggle)
    }

    @ViewBuilder
    private var progress: some View {
        if let text = model.content.progressText(for: list.kind) {
            Text(text)
                .font(.app(.small, .semibold))
                .foregroundStyle(Theme.text)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Theme.sage, in: Capsule())
                .accessibilityIdentifier("list-progress")
        }
    }

    private var header: some View {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: list.kind.systemImage)
                        .font(.app(.heading, .semibold))
                        .foregroundStyle(Theme.muted)
                        .accessibilityHidden(true)
                    // A long name breaks into two lines or shrinks a little, it never pushes anything out.
                    Text(current.name)
                        .font(.app(.title, .bold))
                        .foregroundStyle(Theme.text)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    ListMenu(
                        model: model, list: current, editMode: $editMode, askToMakeTasks: $askToMakeTasks,
                        change: $change, close: close
                    )
                }
                if let message = model.errorMessage {
                    ErrorBanner(message: message)
                }
                if model.isSorting {
                    HStack(spacing: 10) {
                        ProgressView().tint(Theme.accent)
                        Text(tr("Ich sortiere …", "Sorting …"))
                            .font(.app(.detail, .semibold))
                            .foregroundStyle(Theme.text)
                    }
                    .accessibilityElement(children: .combine)
                }
                if let notice = model.notice {
                    Text(notice)
                        .font(.app(.detail, .semibold))
                        .foregroundStyle(Theme.text)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Theme.sage, in: Capsule())
                        .accessibilityIdentifier("list-notice")
                }
                if model.content.items.isEmpty {
                    Text(tr("Noch keine Einträge. Schreib unten auf, was fehlt.",
                            "No entries yet. Note at the bottom what is missing."))
                        .font(.app(.detail))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, minHeight: 90)
                        .accessibilityIdentifier("list-empty")
                }
            }
    }

    private func assigneeName(_ item: CustomListItem) -> String? {
        guard let id = item.assigneeId else { return nil }
        return model.members.first { $0.id == id }?.name
    }
}
