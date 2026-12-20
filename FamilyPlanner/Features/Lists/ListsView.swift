import SwiftUI

/// "Listen": the family's free-form lists (packing list, ...). A tap opens a list.
struct ListsView: View {
    @ObservedObject var model: ListsViewModel
    @State private var draft = ""
    @State private var newKind: CustomListKind = .shopping
    @State private var openList: CustomList?
    @State private var toDelete: CustomList?
    @State private var toCopy: CustomList?
    @State private var toRename: CustomList?
    @State private var renameName = ""
    @State private var copyName = ""
    @State private var swipeClaim = SwipeClaim()

    var body: some View {
        if let list = openList {
            ListDetailView(model: model, list: list) {
                openList = nil
            }
        } else {
            overview
        }
    }

    private var overview: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Listen")
                    .font(Theme.display(36))
                    .foregroundStyle(Theme.text)
                if let message = model.errorMessage {
                    ErrorBanner(message: message)
                }
                addRow
                if model.lists.isEmpty {
                    Text("Noch keine Liste. Lege oben die erste an, zum Beispiel eine Einkaufsliste.")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 90)
                        .accessibilityIdentifier("lists-empty")
                }
                ForEach(model.lists) { list in
                    row(list)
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
                if let list = toCopy { Task { openList = await model.duplicate(list, as: copyName) } }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Alle Einträge werden übernommen, ohne Haken.")
        }
    }

    private var addRow: some View {
        HStack(spacing: 10) {
            kindMenu
            TextField("Neue Liste", text: $draft)
                .font(.system(size: 15))
                .submitLabel(.done)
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
        .onTapGesture { openList = list }
        .accessibilityAddTraits(.isButton)
        .swipeToDelete(claim: swipeClaim, onDelete: { toDelete = list })
        .contextMenu {
            Button("Bearbeiten", systemImage: "pencil") {
                renameName = list.name
                toRename = list
            }
            Menu("Art ändern", systemImage: list.kind.systemImage) {
                ForEach(CustomListKind.allCases, id: \.self) { kind in
                    Button(kind.title, systemImage: kind.systemImage) {
                        Task { await model.changeKind(of: list, to: kind) }
                    }
                }
            }
            Button("Kopieren (als Vorlage)", systemImage: "doc.on.doc") {
                copyName = "\(list.name) (Kopie)"
                toCopy = list
            }
            Button("Löschen", systemImage: "trash", role: .destructive) { toDelete = list }
        }
        .accessibilityIdentifier("list-\(list.id)")
    }

    private func create() {
        let name = draft
        draft = ""
        let kind = newKind
        Task { openList = await model.create(name: name, kind: kind) }
    }
}
