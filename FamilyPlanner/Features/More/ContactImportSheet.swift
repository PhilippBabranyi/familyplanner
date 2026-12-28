import SwiftUI

/// "Aus Kontakten": the birthdays of the contacts that are not in the list yet, to pick from. iOS asks for the
/// permission the first time.
struct ContactImportSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var model: OccasionsModel
    let contacts: ContactBirthdayProviding

    private enum Phase: Equatable {
        case loading
        case denied
        case failed
        case ready([ContactBirthday])
    }

    @State private var phase = Phase.loading
    @State private var picked: Set<String> = []
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Aus Kontakten")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Importieren") { save() }
                            .disabled(picked.isEmpty || isSaving)
                            .accessibilityIdentifier("contacts-import")
                    }
                }
        }
        .task { await load() }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            ProgressView().tint(Theme.accent).frame(maxWidth: .infinity, maxHeight: .infinity)
        case .denied:
            message("Der Zugriff auf die Kontakte ist nicht erlaubt. Du kannst ihn in den iPhone-Einstellungen "
                + "unter Familienplaner einschalten.", id: "contacts-denied")
        case .failed:
            message("Die Kontakte konnten nicht gelesen werden.", id: "contacts-failed")
        case .ready(let found) where found.isEmpty:
            message("Keine neuen Geburtstage in den Kontakten gefunden.", id: "contacts-empty")
        case .ready(let found):
            List {
                Section {
                    ForEach(found) { contact in row(contact) }
                } footer: {
                    Text("Als Geburtstag mit Erinnerung eine Woche vorher. Das kannst du danach pro Anlass ändern.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
        }
    }

    private func row(_ contact: ContactBirthday) -> some View {
        Button {
            if picked.contains(contact.id) { picked.remove(contact.id) } else { picked.insert(contact.id) }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(contact.name).foregroundStyle(Theme.text)
                    Text(dayText(contact)).font(.system(size: 13)).foregroundStyle(Theme.muted)
                }
                Spacer()
                if picked.contains(contact.id) {
                    Image(systemName: "checkmark").foregroundStyle(Theme.accent)
                }
            }
        }
        .accessibilityIdentifier("contact-\(contact.name)")
    }

    private func dayText(_ contact: ContactBirthday) -> String {
        let base = "\(contact.day). \(OccasionFormat.monthNames[contact.month - 1])"
        return contact.year.map { "\(base) \($0)" } ?? base
    }

    private func message(_ text: String, id: String) -> some View {
        Text(text)
            .font(.system(size: 15))
            .foregroundStyle(Theme.muted)
            .multilineTextAlignment(.center)
            .padding(32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityIdentifier(id)
    }

    private func load() async {
        do {
            let all = try await contacts.birthdays()
            let found = ContactImport.candidates(from: all, existing: model.occasions)
            picked = Set(found.map(\.id))
            phase = .ready(found)
        } catch ContactsError.denied {
            phase = .denied
        } catch {
            phase = .failed
        }
    }

    private func save() {
        guard case .ready(let found) = phase else { return }
        isSaving = true
        let drafts = found.filter { picked.contains($0.id) }.map(ContactImport.draft)
        Task {
            let saved = await model.saveAll(drafts)
            isSaving = false
            if saved == drafts.count {
                Haptics.saved()
                dismiss()
            }
        }
    }
}
