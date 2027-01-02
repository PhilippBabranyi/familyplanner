import SwiftUI

/// "Mehr > Anlässe": birthdays, days of remembrance and anniversaries that come back every year, the next one first.
struct OccasionsView: View {
    @ObservedObject var model: OccasionsModel
    let contacts: ContactBirthdayProviding
    @State private var showsContacts = false
    @State private var editor: OccasionEditorTarget?
    @State private var search = ""
    @AppStorage("occasions.order") private var orderRaw = OccasionOrder.nextFirst.rawValue

    private var order: OccasionOrder { OccasionOrder(rawValue: orderRaw) ?? .nextFirst }

    private var shown: [Occasion] { model.visible(matching: search, order: order) }

    private var searchAndOrder: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted)
                TextField(tr("Name suchen", "Search name"), text: $search)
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
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(Theme.surface, in: Capsule())
            Picker(tr("Reihenfolge", "Order"), selection: $orderRaw) {
                ForEach(OccasionOrder.allCases) { Text($0.title).tag($0.rawValue) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("occasions-order")
        }
    }

    var body: some View {
        List {
            SubpageHead(title: tr("Anlässe", "Occasions")) {
                if let message = model.errorMessage {
                    ErrorBanner(message: message)
                }
                Button { showsContacts = true } label: {
                    Label(tr("Aus Kontakten importieren", "Import from contacts"),
                          systemImage: "person.crop.circle.badge.plus")
                        .font(.app(.detail, .semibold))
                        .foregroundStyle(Theme.muted)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("occasions-import")
                if !model.occasions.isEmpty { searchAndOrder }
            }
            if model.occasions.isEmpty, model.hasLoaded {
                Text(tr("Noch kein Anlass. Lege mit dem Plus den ersten an, zum Beispiel einen Geburtstag.",
                        "No occasion yet. Add the first one with the plus, for example a birthday."))
                    .font(.app(.detail))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 90)
                    .accessibilityIdentifier("occasions-empty")
                    .listCard()
            }
            if !model.occasions.isEmpty, shown.isEmpty {
                Text(tr("Kein Anlass gefunden.", "No occasion found."))
                    .font(.app(.detail))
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
                        SwipeDeleteAction { Task { _ = await model.delete(id: occasion.id) } }
                    }
            }
            listEnd()
        }
        .screenList(spacing: 10)
        .accessibilityIdentifier("screen-occasions")
        .refreshable { await model.load() }
        .task { await model.load() }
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
            Text(occasion.kind.symbol).font(.app(.sign))
            VStack(alignment: .leading, spacing: 2) {
                Text(occasion.name)
                    .font(.app(.body, .semibold))
                    .foregroundStyle(Theme.text)
                Text(OccasionFormat.dayAndMonth(occasion))
                    .font(.app(.small))
                    .foregroundStyle(Theme.muted)
            }
            Spacer()
            Text(dayText)
                .font(.app(.small, .semibold))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: Theme.card)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("occasion-\(occasion.name)")
    }
}

enum OccasionFormat {
    /// The month names in the chosen language. Computed, not stored, so it follows a language switch.
    static var monthNames: [String] {
        let formatter = DateFormatter()
        formatter.locale = LanguageManager.shared.language.locale
        return formatter.monthSymbols
    }

    /// "17. Mai" or "17. Mai 1980"; in English "May 17" or "May 17, 1980".
    static func dayAndMonth(_ occasion: Occasion) -> String {
        let month = monthNames[max(0, min(11, occasion.month - 1))]
        let base = tr("\(occasion.day). \(month)", "\(month) \(occasion.day)")
        return occasion.year.map { tr("\(base) \($0)", "\(base), \($0)") } ?? base
    }
}
