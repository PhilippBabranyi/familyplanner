import Foundation

/// One contact with a birthday, as it comes from the contacts app (or from the demo).
struct ContactBirthday: Identifiable, Equatable {
    let name: String
    let month: Int
    let day: Int
    /// The year of birth; nil if the contact has none (the contacts app uses 1604 or nothing for that).
    let year: Int?

    var id: String { "\(name)|\(month)|\(day)" }
}

/// Turns contacts into birthdays that can be imported: only real days, not those that are in the list already.
enum ContactImport {
    /// A year before this is how the contacts app says "no year".
    static let firstRealYear = 1800

    static func candidates(from contacts: [ContactBirthday], existing: [Occasion]) -> [ContactBirthday] {
        var seen = Set(existing.filter { $0.kind == .birthday }.map { key($0.name, $0.month, $0.day) })
        var result: [ContactBirthday] = []
        for contact in contacts.sorted(by: { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }) {
            let name = contact.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, name.count <= 80, (1...12).contains(contact.month),
                  (1...OccasionDraft.lastDay(ofMonth: contact.month)).contains(contact.day) else { continue }
            guard seen.insert(key(name, contact.month, contact.day)).inserted else { continue }
            result.append(ContactBirthday(
                name: name, month: contact.month, day: contact.day,
                year: contact.year.flatMap { $0 >= firstRealYear ? $0 : nil }
            ))
        }
        return result
    }

    /// The contacts whose name contains the search text (any case, with or without accents). No text shows all.
    static func filter(_ contacts: [ContactBirthday], matching query: String) -> [ContactBirthday] {
        let words = query.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return contacts }
        return contacts.filter { contact in
            words.allSatisfy { contact.name.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
        }
    }

    /// Ticks or unticks exactly the contacts that are shown; the ones hidden by a search keep their state.
    static func setting(_ picked: Set<String>, to selected: Bool, for shown: [ContactBirthday]) -> Set<String> {
        let ids = Set(shown.map(\.id))
        return selected ? picked.union(ids) : picked.subtracting(ids)
    }

    static func draft(for contact: ContactBirthday) -> OccasionDraft {
        OccasionDraft(
            name: contact.name, kind: .birthday, month: contact.month, day: contact.day, year: contact.year,
            remindDays: 7
        )
    }

    private static func key(_ name: String, _ month: Int, _ day: Int) -> String {
        "\(name.lowercased())|\(month)|\(day)"
    }
}
