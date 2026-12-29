import SwiftUI

/// "Listen": the family's free-form lists (packing list, ...). A tap opens a list.
struct ListsView: View {
    @ObservedObject var model: ListsViewModel
    let open: (CustomList) -> Void
    @State private var draft = ""
    @State private var newKind: CustomListKind = .shopping
    @State private var toDelete: CustomList?
    @State private var toCopy: CustomList?
    @State private var toRename: CustomList?
    @State private var renameName = ""
    @State private var copyName = ""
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
                PageTitle("Listen")
                if let message = model.errorMessage {
                    ErrorBanner(message: message)
                }
                addRow
            }
            .listCard()
            .id(Self.top)
            if model.lists.isEmpty {
                Text("Noch keine Liste. Lege oben die erste an, zum Beispiel eine Einkaufsliste.")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 90)
                    .accessibilityIdentifier("lists-empty")
                    .listCard()
            }
            ForEach(model.openLists) { list in listRow(list) }
            if !model.archivedLists.isEmpty {
                FoldHeader(
                    title: "Archiv", id: "lists-archive-header", count: model.archivedLists.count,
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
        .confirmDelete(
            $toDelete, title: "Liste löschen?", name: { "\($0.name) mit allen Einträgen" },
            onDelete: { list in Task { await model.delete(list) } }
        )
        .alert("Liste umbenennen", isPresented: Binding(get: { toRename != nil }, set: { if !$0 { toRename = nil } })) {
            TextField("Name", text: $renameName)
            Button("Sichern") {
                if let list = toRename { Task { await model.rename(list, to: renameName) } }
            }
            Button("Abbrechen", role: .cancel) {}
        }
        .alert("Liste kopieren", isPresented: Binding(get: { toCopy != nil }, set: { if !$0 { toCopy = nil } })) {
            TextField("Name der Kopie", text: $copyName)
            Button("Kopieren") {
                if let list = toCopy { copy(list) }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Alle Einträge werden übernommen, ohne Haken.")
        }
    }

    private func listRow(_ list: CustomList) -> some View {
        row(list)
            .listCard()
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                SwipeDeleteAction { toDelete = list }
            }
            .swipeActions(edge: .leading, allowsFullSwipe: false) {
                Button { Task { await model.setArchived(list, !list.isArchived) } } label: {
                    Label(list.isArchived ? "Wieder öffnen" : "Archivieren",
                          systemImage: list.isArchived ? "tray.and.arrow.up" : "archivebox")
                }
                .tint(Theme.accent)
            }
    }

    private var addRow: some View {
        HStack(spacing: 10) {
            kindMenu
            TextField("Neue Liste", text: $draft)
                .font(.system(size: 15))
                .submitLabel(.done)
                .focused($isNaming)
                .onSubmit(create)
                .padding(.horizontal, 20)
                .frame(height: 52)
                .background(Theme.surface, in: Capsule())
                .accessibilityIdentifier("lists-input")
            Button(action: create) {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.surface)
                    .frame(width: 52, height: 52)
                    .background(Theme.accent, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Liste anlegen")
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
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.text)
                .frame(width: 52, height: 52)
                .background(Theme.surface, in: Circle())
        }
        .accessibilityLabel("Art der Liste: \(newKind.title)")
        .accessibilityIdentifier("lists-kind")
    }

    private func row(_ list: CustomList) -> some View {
        // A tap gesture, not a Button: a Button would also fire when the finger lifts after a swipe.
        HStack(spacing: 12) {
            Image(systemName: list.kind.systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .frame(width: 22)
                .accessibilityHidden(true)
            Text(list.name)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.text)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.muted)
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 52)
        .background(Theme.surface, in: Capsule())
        .contentShape(Capsule())
        .onTapGesture { open(list) }
        .accessibilityAddTraits(.isButton)
        .contextMenu {
            Button("Bearbeiten", systemImage: "pencil") {
                renameName = list.name
                toRename = list
            }
            Button("Kopieren (als Vorlage)", systemImage: "doc.on.doc") {
                copyName = "\(list.name) (Kopie)"
                toCopy = list
            }
            Button(
                list.isArchived ? "Wieder öffnen" : "Archivieren",
                systemImage: list.isArchived ? "tray.and.arrow.up" : "archivebox"
            ) { Task { await model.setArchived(list, !list.isArchived) } }
            Button("Löschen", systemImage: "trash", role: .destructive) { toDelete = list }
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

    private func copy(_ list: CustomList) {
        Task {
            if let copy = await model.duplicate(list, as: copyName) { open(copy) }
        }
    }
}
