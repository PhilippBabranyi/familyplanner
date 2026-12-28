import SwiftUI

/// "Mehr > Anlässe": birthdays, days of remembrance and anniversaries that come back every year, the next one first.
struct OccasionsView: View {
    @ObservedObject var model: OccasionsModel
    let contacts: ContactBirthdayProviding
    let back: () -> Void
    @State private var showsContacts = false
    @State private var editor: OccasionEditorTarget?
    @State private var deleting: Occasion?
    @State private var search = ""
    @AppStorage("occasions.order") private var orderRaw = OccasionOrder.nextFirst.rawValue

    private var order: OccasionOrder { OccasionOrder(rawValue: orderRaw) ?? .nextFirst }

    private var shown: [Occasion] { model.visible(matching: search, order: order) }

    private var searchAndOrder: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted)
                TextField("Name suchen", text: $search)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .foregroundStyle(Theme.text)
                    .accessibilityIdentifier("occasions-search")
                if !search.isEmpty {
                    Button { search = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.muted)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("occasions-search-clear")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 10))
            Picker("Reihenfolge", selection: $orderRaw) {
                ForEach(OccasionOrder.allCases) { Text($0.title).tag($0.rawValue) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("occasions-order")
        }
    }

    var body: some View {
        List {
            VStack(alignment: .leading, spacing: 14) {
                Button(action: back) {
                    Label("Mehr", systemImage: "chevron.left")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("occasions-back")
                Text("Anlässe")
                    .font(Theme.display(36))
                    .foregroundStyle(Theme.text)
                if let message = model.errorMessage {
                    ErrorBanner(message: message)
                }
                Button { showsContacts = true } label: {
                    Label("Aus Kontakten importieren", systemImage: "person.crop.circle.badge.plus")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("occasions-import")
                if !model.occasions.isEmpty { searchAndOrder }
            }
            .listCard(top: 24)
            if model.occasions.isEmpty, model.hasLoaded {
                Text("Noch kein Anlass. Lege mit dem Plus den ersten an, zum Beispiel einen Geburtstag.")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 90)
                    .accessibilityIdentifier("occasions-empty")
                    .listCard()
            }
            if !model.occasions.isEmpty, shown.isEmpty {
                Text("Kein Anlass gefunden.")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, minHeight: 60)
                    .accessibilityIdentifier("occasions-no-match")
                    .listCard()
            }
            ForEach(shown) { occasion in
                OccasionListRow(occasion: occasion, dayText: model.dayText(occasion))
                    .contentShape(Rectangle())
                    .onTapGesture { editor = OccasionEditorTarget(occasion: occasion) }
                    .listCard()
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        SwipeDeleteAction { deleting = occasion }
                    }
            }
            listEnd()
        }
        .screenList(spacing: 10)
        .accessibilityIdentifier("screen-occasions")
        .refreshable { await model.load() }
        .task { await model.load() }
        .addButton(identifier: "add-occasion") { editor = OccasionEditorTarget(occasion: nil) }
        .confirmDelete(
            $deleting,
            title: "Anlass löschen?",
            name: { $0.name },
            onDelete: { occasion in Task { _ = await model.delete(id: occasion.id) } }
        )
        .sheet(isPresented: $showsContacts) {
            ContactImportSheet(model: model, contacts: contacts)
        }
        .sheet(item: $editor) { target in
            OccasionFormSheet(model: model, target: target)
        }
    }
}

/// Which occasion the form changes; nil makes a new one.
struct OccasionEditorTarget: Identifiable {
    let id = UUID()
    let occasion: Occasion?
}

/// One occasion as a card: symbol and name, the day, and how long it is until then.
private struct OccasionListRow: View {
    let occasion: Occasion
    let dayText: String

    var body: some View {
        HStack(spacing: 14) {
            Text(occasion.kind.symbol).font(.system(size: 28))
            VStack(alignment: .leading, spacing: 2) {
                Text(occasion.name)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Text(OccasionFormat.dayAndMonth(occasion))
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
            }
            Spacer()
            Text(dayText)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("occasion-\(occasion.name)")
    }
}

enum OccasionFormat {
    static let monthNames: [String] = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        return formatter.monthSymbols
    }()

    /// "17. Mai" or "17. Mai 1980".
    static func dayAndMonth(_ occasion: Occasion) -> String {
        let base = "\(occasion.day). \(monthNames[max(0, min(11, occasion.month - 1))])"
        return occasion.year.map { "\(base) \($0)" } ?? base
    }
}
