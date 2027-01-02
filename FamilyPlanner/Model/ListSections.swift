import Foundation

extension CustomListContent {
    /// What is still open, under its headings (same order as `sections`). Headings without an open item are left out.
    var openSections: [Section] {
        sections.compactMap { section in
            let open = section.items.filter { !$0.isDone }
            return open.isEmpty ? nil : Section(title: section.title, items: open)
        }
    }

    /// Everything that is ticked off, in the order of the list. It is shown at the bottom, folded.
    var doneItems: [CustomListItem] {
        sections.flatMap(\.items).filter(\.isDone)
    }
}

extension CustomListContent {
    /// The heading as it is stored in an item, for the heading as it is shown ("Allgemein" is no heading).
    static func storedSection(forTitle title: String) -> String { title == generalTitle ? "" : title }

    /// All items, with the open ones of one heading in the order that dragging gave (`from` and `to` as in
    /// `onMove`: the position is counted before anything was taken out).
    func reordered(section title: String, from offsets: IndexSet, to destination: Int) -> [CustomListItem] {
        let stored = Self.storedSection(forTitle: title)
        var open = items.filter { $0.section == stored && !$0.isDone }
        let moved = offsets.sorted().compactMap { open.indices.contains($0) ? open[$0] : nil }
        let before = offsets.filter { $0 < destination }.count
        for offset in offsets.sorted().reversed() where open.indices.contains(offset) { open.remove(at: offset) }
        open.insert(contentsOf: moved, at: min(max(destination - before, 0), open.count))
        var queue = ArraySlice(open)
        return items.map { item in
            item.section == stored && !item.isDone ? queue.removeFirst() : item
        }
    }

    /// All items, with this one under another heading, at the end of it.
    func moving(itemId: String, toSection title: String) -> [CustomListItem] {
        guard var moved = items.first(where: { $0.id == itemId }) else { return items }
        let stored = Self.storedSection(forTitle: title)
        var rest = items.filter { $0.id != itemId }
        moved.section = stored
        let last = rest.lastIndex { $0.section == stored }
        rest.insert(moved, at: last.map { $0 + 1 } ?? rest.count)
        return rest
    }
}

/// Which headings of a list are folded. Everything is open, except the ticked-off items at the bottom.
struct ListFolding: Equatable {
    private(set) var collapsed: Set<String> = []
    private(set) var showsDone = false

    func isCollapsed(_ title: String) -> Bool { collapsed.contains(title) }

    mutating func toggle(_ title: String) {
        if collapsed.contains(title) { collapsed.remove(title) } else { collapsed.insert(title) }
    }

    mutating func toggleDone() { showsDone.toggle() }

    /// Something was added there: it must not stay hidden.
    mutating func open(_ title: String) { collapsed.remove(title) }
}

extension ShoppingGroup {
    private static let produceWords = [
        "apfel", "äpfel", "banane", "birne", "tomate", "gurke", "salat", "kartoffel", "zwiebel", "knoblauch",
        "paprika", "möhre", "karotte", "zitrone", "orange", "kohl", "pilz", "champignon", "brokkoli", "spinat",
        "beere", "obst", "gemüse", "petersilie", "basilikum", "ingwer", "lauch", "zucchini", "avocado",
        "mandarine", "traube", "kürbis", "sellerie", "radieschen", "mais", "kräuter"
    ]
    private static let bakingWords = [
        "mehl", "zucker", "backpulver", "hefe", "vanille", "kakao", "schokolade", "mandel", "nuss", "nüsse",
        "stärke", "rosine", "backpapier", "natron", "zimt", "gelatine", "marzipan"
    ]
    private static let householdWords = [
        "seife", "spülmittel", "waschmittel", "klopapier", "toilettenpapier", "küchenrolle", "müllbeutel",
        "müllsack", "schwamm", "zahnpasta", "shampoo", "duschgel", "windel", "taschentuch", "batterie",
        "glühbirne", "kerze", "alufolie", "frischhaltefolie", "putzmittel", "reiniger", "spüli"
    ]

    /// The group of the supermarket an item most likely belongs to. A guess from the name; the rest is "Sonstiges".
    static func guess(for name: String) -> ShoppingGroup {
        let lowered = name.lowercased()
        // Baking paper must not end up with the fruit, "Zitronensaft" is fruit: the first matching group wins.
        // German words are found anywhere in the name, English words as whole words (see `ShoppingWords`).
        let candidates: [(group: ShoppingGroup, words: ShoppingWords.Pair)] = [
            (.baking, .init(german: bakingWords, english: ShoppingWords.baking)),
            (.household, .init(german: householdWords, english: ShoppingWords.household)),
            (.produce, .init(german: produceWords, english: ShoppingWords.produce))
        ]
        for candidate in candidates
        where candidate.words.german.contains(where: { lowered.contains($0) })
            || ShoppingWords.contains(name, anyOf: candidate.words.english) {
            return candidate.group
        }
        return .other
    }
}

extension CustomListKind {
    /// The heading a new item gets when none was chosen: on a shopping list the group of the supermarket.
    func defaultSection(for name: String) -> String {
        self == .shopping ? ShoppingGroup.guess(for: name).rawValue : ""
    }
}

extension CustomListKind {
    /// The heading of the ticked-off items at the bottom.
    var doneTitle: String { self == .shopping ? tr("Im Korb", "In the basket") : tr("Erledigt", "Done") }
}
