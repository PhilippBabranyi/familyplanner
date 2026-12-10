import SwiftUI

/// The items of one list: tap to tick, long press to delete, "+" to add.
struct ListDetailView: View {
    @ObservedObject var model: ListsViewModel
    let list: CustomList
    let close: () -> Void
    @State private var showForm = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Button(action: close) {
                    Label("Listen", systemImage: "chevron.left")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }
                .accessibilityIdentifier("list-back")
                HStack(alignment: .firstTextBaseline) {
                    Text(list.name)
                        .font(Theme.display(32))
                        .foregroundStyle(Theme.text)
                    Spacer()
                    if let progress = model.content.progressText {
                        Text(progress)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.text)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(Theme.sage, in: Capsule())
                    }
                }
                if let message = model.errorMessage {
                    ErrorBanner(message: message)
                }
                addButton
                if model.content.items.isEmpty {
                    Text("Noch keine Einträge.")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, minHeight: 90)
                        .accessibilityIdentifier("list-empty")
                }
                ForEach(model.content.sections) { section in
                    Text(section.title.uppercased())
                        .font(.system(size: 12, weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(Theme.muted)
                        .padding(.horizontal, 8)
                        .padding(.top, 6)
                    ForEach(section.items) { item in
                        ListItemRow(item: item, assignee: assigneeName(item)) {
                            Task { await model.toggle(item) }
                        }
                        .contextMenu {
                            Button("Löschen", systemImage: "trash", role: .destructive) {
                                Task { await model.remove(item) }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 110)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .refreshable { await model.open(list) }
        .task { await model.open(list) }
        .sheet(isPresented: $showForm) {
            ListItemForm(sections: model.content.sectionTitles, members: model.members) { draft in
                await model.add(draft, to: list)
            }
        }
    }

    private var addButton: some View {
        Button {
            showForm = true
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

    private func assigneeName(_ item: CustomListItem) -> String? {
        guard let id = item.assigneeId else { return nil }
        return model.members.first { $0.id == id }?.name
    }
}

private struct ListItemRow: View {
    let item: CustomListItem
    let assignee: String?
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 12) {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 26))
                    .foregroundStyle(item.isDone ? Theme.accent : Theme.seed)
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
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(minHeight: 52)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("list-item-\(item.id)")
    }
}
