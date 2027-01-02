import Foundation

/// A free-form list of the family, e.g. a packing list. Its items are loaded separately.
struct CustomList: Identifiable, Hashable {
    let id: String
    var name: String
    var kind: CustomListKind = .general
    /// A finished list (the Christmas shopping list after Christmas): it moves to the archive at the bottom.
    var isArchived = false
}

/// What a list is for. It decides the icon and a few details, nothing else.
enum CustomListKind: CaseIterable, Hashable {
    case shopping, packing, tasks, general

    var title: String {
        switch self {
        case .shopping: tr("Einkauf", "Shopping")
        case .packing: tr("Packliste", "Packing")
        case .tasks: tr("Aufgaben", "Tasks")
        case .general: tr("Sonstiges", "Other")
        }
    }

    var systemImage: String {
        switch self {
        case .shopping: "cart"
        case .packing: "suitcase"
        case .tasks: "checklist"
        case .general: "list.bullet"
        }
    }

    /// The word in the database.
    var databaseValue: String {
        switch self {
        case .shopping: "shopping"
        case .packing: "packing"
        case .tasks: "tasks"
        case .general: "general"
        }
    }

    /// An unknown or missing word gives an ordinary list, so that a newer database never breaks the app.
    init(databaseValue: String?) {
        self = Self.allCases.first { $0.databaseValue == databaseValue } ?? .general
    }

    /// Headings offered when adding an item: the groups of the supermarket for a shopping list.
    var suggestedSections: [String] {
        self == .shopping ? ShoppingGroup.allCases.map(\.rawValue) : []
    }

    /// What ticking an item off means.
    var doneWord: String { self == .shopping ? tr("im Korb", "in the basket") : tr("erledigt", "done") }
}

struct CustomListItem: Identifiable, Equatable {
    let id: String
    var name: String
    var quantity = ""
    var note = ""
    /// Heading the item is shown under, e.g. "Kleidung". Empty: no heading.
    var section = ""
    /// The id of the person it is for (as `Member.id`), nil: nobody in particular.
    var assigneeId: String?
    var isDone = false
}

extension CustomListItem {
    /// Takes over what the form delivers. Whether the item is ticked off stays as it is.
    mutating func apply(_ draft: CustomListItemDraft) {
        name = draft.name
        quantity = draft.quantity
        note = draft.note
        section = draft.section
        assigneeId = draft.assigneeId
    }

    var draft: CustomListItemDraft {
        CustomListItemDraft(name: name, quantity: quantity, note: note, section: section, assigneeId: assigneeId)
    }
}

/// What the form of a new item delivers.
struct CustomListItemDraft: Equatable {
    var name = ""
    var quantity = ""
    var note = ""
    var section = ""
    var assigneeId: String?

    /// The draft with all texts trimmed, or nil if the name is blank.
    var cleaned: CustomListItemDraft? {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return nil }
        func trimmed(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
        return CustomListItemDraft(
            name: trimmedName, quantity: trimmed(quantity), note: trimmed(note),
            section: trimmed(section), assigneeId: assigneeId
        )
    }
}

/// The items of one list, ready to show.
struct CustomListContent: Equatable {
    struct Section: Identifiable, Equatable {
        let title: String
        let items: [CustomListItem]

        var id: String { title }
    }

    static let generalTitle = "Allgemein"

    var items: [CustomListItem]

    /// Items without a heading come first, then the headings in the order they were created. Within a section the
    /// open items come first, finished ones sink to the bottom.
    var sections: [Section] {
        var titles: [String] = []
        for item in items where !titles.contains(item.section) { titles.append(item.section) }
        titles = titles.filter(\.isEmpty) + titles.filter { !$0.isEmpty }
        return titles.map { title in
            let inSection = items.filter { $0.section == title }
            let ordered = inSection.filter { !$0.isDone } + inSection.filter(\.isDone)
            return Section(title: title.isEmpty ? Self.generalTitle : title, items: ordered)
        }
    }

    var doneCount: Int { items.filter(\.isDone).count }

    /// "14 von 32 erledigt", nil for an empty list.
    var progressText: String? { progressText(for: .general) }

    /// "14 von 32 im Korb" for a shopping list, nil for an empty list.
    func progressText(for kind: CustomListKind) -> String? {
        items.isEmpty ? nil : "\(doneCount) \(tr("von", "of")) \(items.count) \(kind.doneWord)"
    }

    /// The headings already used, to offer them again when adding an item.
    var sectionTitles: [String] { sectionTitles(for: .general) }

    /// The same, plus the headings that the kind of list suggests.
    func sectionTitles(for kind: CustomListKind) -> [String] {
        var titles: [String] = []
        for item in items where !item.section.isEmpty && !titles.contains(item.section) { titles.append(item.section) }
        for suggested in kind.suggestedSections where !titles.contains(suggested) { titles.append(suggested) }
        return titles
    }

    /// The items of a copy of this list: everything as before, nothing ticked off.
    var templateCopy: [CustomListItemDraft] {
        items.map {
            CustomListItemDraft(
                name: $0.name, quantity: $0.quantity, note: $0.note, section: $0.section, assigneeId: $0.assigneeId
            )
        }
    }
}
