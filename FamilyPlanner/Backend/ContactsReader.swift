import Contacts
import Foundation

/// Where the birthdays of the contacts come from. The demo has its own, invented ones.
protocol ContactBirthdayProviding {
    func birthdays() async throws -> [ContactBirthday]
}

enum ContactsError: Error, Equatable {
    /// The person did not allow the access (or switched it off in the settings).
    case denied
}

/// Reads the birthdays from the contacts app, only after the person allowed it, and only when they asked for the
/// import. Nothing is stored on the phone; the names go to the family's database only for the ones picked.
struct SystemContacts: ContactBirthdayProviding {
    func birthdays() async throws -> [ContactBirthday] {
        let store = CNContactStore()
        guard try await store.requestAccess(for: .contacts) else { throw ContactsError.denied }
        let keys: [CNKeyDescriptor] = [
            CNContactGivenNameKey as CNKeyDescriptor, CNContactFamilyNameKey as CNKeyDescriptor,
            CNContactNicknameKey as CNKeyDescriptor, CNContactBirthdayKey as CNKeyDescriptor
        ]
        let request = CNContactFetchRequest(keysToFetch: keys)
        var found: [ContactBirthday] = []
        try store.enumerateContacts(with: request) { contact, _ in
            guard let birthday = contact.birthday, let month = birthday.month, let day = birthday.day else { return }
            let name = [contact.givenName, contact.familyName].filter { !$0.isEmpty }.joined(separator: " ")
            found.append(ContactBirthday(
                name: name.isEmpty ? contact.nickname : name, month: month, day: day, year: birthday.year
            ))
        }
        return found
    }
}

/// Invented contacts for the demo (previews and UI tests).
struct DemoContacts: ContactBirthdayProviding {
    func birthdays() async throws -> [ContactBirthday] {
        [
            ContactBirthday(name: "Clara Beispiel", month: 3, day: 9, year: 1975),
            ContactBirthday(name: "Anna Test", month: 5, day: 17, year: 1980),
            ContactBirthday(name: "Dora Muster", month: 8, day: 30, year: 1604),
            ContactBirthday(name: "Leer Test", month: 2, day: 30, year: nil)
        ]
    }
}
