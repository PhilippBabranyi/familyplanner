import SwiftUI

/// "Listen": the family's free-form lists (packing list, ...). A tap opens a list.
struct ListsView: View {
    @ObservedObject var model: ListsViewModel
    let open: (CustomList) -> Void
    @State private var draft = ""
    @State private var newKind: CustomListKind = .shopping
    @State private var change: ListChange?
    /// True while the name of a new list is typed.
    @FocusState private var isNaming: Bool
    /// The archive is closed whenever the page is opened.
    @State private var showsArchive = false

    var body: some View {
        ScrollViewReader { scroll in
            lists
                .onAppear { nameNewList(scroll) }
                .onChange(of: model.asksForNewList) { _, _ in nameNewList(scroll) }
        }
    }

    /// "Einkauf oder Liste" behind the plus leads to the field for the name. That field is at the top and may have left
    /// the screen.
    private func nameNewList(_ scroll: ScrollViewProxy) {
        guard model.asksForNewList else { return }
        model.asksForNewList = false
        Task {
            withAnimation { scroll.scrollTo(Self.top, anchor: .top) }
            // The list builds the field only when it is on the screen again.
            try? await Task.sleep(for: .milliseconds(400))
            isNaming = true
        }
    }

    private static let top = "lists-top"

    private var lists: some View {
        List {
            VStack(alignment: .leading, spacing: 14) {
                PageTitle(tr("Listen", "Lists"))
                if let message = model.errorMessage {
                    ErrorBanner(message: message)
                }
                addRow
            }
            .listCard()
            .id(Self.top)
            if model.lists.isEmpty {
                Text(tr("Noch keine Liste. Lege oben die erste an, zum Beispiel eine Einkaufsliste.",
                        "No list yet. Add the first one at the top, for example a shopping list."))
                    .font(.app(.detail))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 90)
                    .accessibilityIdentifier("lists-empty")
                    .listCard()
            }
            ForEach(model.openLists) { list in listRow(list) }
            if !model.archivedLists.isEmpty {
                FoldHeader(
                    title: tr("Archiv", "Archive"), id: "lists-archive-header", count: model.archivedLists.count,
                    folded: !showsArchive
                ) { withAnimation { showsArchive.toggle() } }
                .listCard(top: 10)
                if showsArchive {
                    ForEach(model.archivedLists) { list in listRow(list) }
                }
            }
            listEnd()
        }
        .screenList()
        .accessibilityIdentifier("screen-lists")
        .refreshable { await model.load() }
        .task { await model.load() }
        // The page itself stays alive while others are open; the archive is meant to be closed at every visit.
        .onDisappear { showsArchive = false }
        .modifier(ListEditing(model: model, change: $change, open: open))
    }

    private func listRow(_ list: CustomList) -> some View {
        row(list)
            .listCard()
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                SwipeDeleteAction { change = ListChange(.delete, list) }
            }
            .swipeActions(edge: .leading, allowsFullSwipe: false) {
                Button { Task { await model.setArchived(list, !list.isArchived) } } label: {
                    Label(list.isArchived ? tr("Wieder öffnen", "Reopen") : tr("Archivieren", "Archive"),
                          systemImage: list.isArchived ? "tray.and.arrow.up" : "archivebox")
                }
                .tint(Theme.accent)
            }
    }

    private var addRow: some View {
        HStack(spacing: 10) {
            kindMenu
            TextField(tr("Neue Liste", "New list"), text: $draft)
                .font(.app(.detail))
                .submitLabel(.done)
                .focused($isNaming)
                .onSubmit(create)
                .padding(.horizontal, 20)
                .frame(height: 52)
                .background(Theme.surface, in: Capsule())
                .accessibilityIdentifier("lists-input")
            Button(action: create) {
                Image(systemName: "plus")
                    .font(.app(.heading, .bold))
                    .foregroundStyle(Theme.surface)
                    .frame(width: 52, height: 52)
                    .background(Theme.accent, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(tr("Liste anlegen", "Add list"))
            .accessibilityIdentifier("lists-add")
        }
    }

    /// Which kind the next list will be; the icon of the kind is shown on the button.
    private var kindMenu: some View {
        Menu {
            ForEach(CustomListKind.allCases, id: \.self) { kind in
                Button {
                    newKind = kind
                } label: {
                    Label(kind.title, systemImage: kind.systemImage)
                }
                .accessibilityIdentifier("lists-kind-\(kind.databaseValue)")
            }
        } label: {
            Image(systemName: newKind.systemImage)
                .font(.app(.body, .semibold))
                .foregroundStyle(Theme.text)
                .frame(width: 52, height: 52)
                .background(Theme.surface, in: Circle())
        }
        .accessibilityLabel("\(tr("Art der Liste", "List type")): \(newKind.title)")
        .accessibilityIdentifier("lists-kind")
    }

    private func row(_ list: CustomList) -> some View {
        // A tap gesture, not a Button: a Button would also fire when the finger lifts after a swipe.
        HStack(spacing: 12) {
            Image(systemName: list.kind.systemImage)
                .font(.app(.body, .semibold))
                .foregroundStyle(Theme.muted)
                .frame(width: 22)
                .accessibilityHidden(true)
            Text(list.name)
                .font(.app(.detail, .semibold))
                .foregroundStyle(Theme.text)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.app(.small, .semibold))
                .foregroundStyle(Theme.muted)
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 52)
        .background(Theme.surface, in: Capsule())
        .contentShape(Capsule())
        .onTapGesture { open(list) }
        .accessibilityAddTraits(.isButton)
        .contextMenu {
            Button(tr("Umbenennen", "Rename"), systemImage: "pencil") { change = ListChange(.rename, list) }
            Button(tr("Kopieren", "Copy"), systemImage: "doc.on.doc") { change = ListChange(.copy, list) }
            Button(
                list.isArchived ? tr("Wieder öffnen", "Reopen") : tr("Archivieren", "Archive"),
                systemImage: list.isArchived ? "tray.and.arrow.up" : "archivebox"
            ) { Task { await model.setArchived(list, !list.isArchived) } }
            Button(tr("Löschen", "Delete"), systemImage: "trash", role: .destructive) {
                change = ListChange(.delete, list)
            }
        }
        .accessibilityIdentifier("list-\(list.id)")
    }

    private func create() {
        let name = draft
        draft = ""
        let kind = newKind
        Task {
            if let list = await model.create(name: name, kind: kind) { open(list) }
        }
    }
}
