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
    @State private var search = ""

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(tr("Aus Kontakten", "From Contacts"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(tr("Abbrechen", "Cancel")) { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(picked.isEmpty
                               ? tr("Importieren", "Import")
                               : tr("Importieren (\(picked.count))", "Import (\(picked.count))")) { save() }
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
            message(tr("Der Zugriff auf die Kontakte ist nicht erlaubt. Du kannst ihn in den iPhone-Einstellungen "
                + "unter Familienplaner einschalten.",
                "Access to Contacts is not allowed. You can turn it on in the iPhone settings under Family Planner."),
                id: "contacts-denied")
        case .failed:
            message(tr("Die Kontakte konnten nicht gelesen werden.", "The contacts could not be read."),
                id: "contacts-failed")
        case .ready(let found) where found.isEmpty:
            message(tr("Keine neuen Geburtstage in den Kontakten gefunden.",
                        "No new birthdays found in your contacts."),
                id: "contacts-empty")
        case .ready(let found):
            readyList(found)
        }
    }

    private func readyList(_ found: [ContactBirthday]) -> some View {
        let shown = ContactImport.filter(found, matching: search)
        return List {
            Section {
                HStack {
                    Button(tr("Alle wählen", "Select all")) {
                        picked = ContactImport.setting(picked, to: true, for: shown)
                    }
                        .accessibilityIdentifier("contacts-select-all")
                    Spacer()
                    Text(tr("\(picked.count) von \(found.count)", "\(picked.count) of \(found.count)"))
                        .font(.app(.small)).foregroundStyle(Theme.muted)
                        .accessibilityIdentifier("contacts-count")
                    Spacer()
                    Button(tr("Keine", "None")) { picked = ContactImport.setting(picked, to: false, for: shown) }
                        .accessibilityIdentifier("contacts-select-none")
                }
                .buttonStyle(.borderless)
            } footer: {
                Text(search.isEmpty ? "" : tr("Die Knöpfe gelten nur für die gefundenen Kontakte.",
                                              "The buttons apply only to the contacts found."))
            }
            Section {
                if shown.isEmpty {
                    Text(tr("Kein Kontakt gefunden.", "No contact found.")).foregroundStyle(Theme.muted)
                        .accessibilityIdentifier("contacts-no-match")
                }
                ForEach(shown) { contact in row(contact) }
            } footer: {
                Text(tr("Als Geburtstag mit Erinnerung eine Woche vorher. Das kannst du danach pro Anlass ändern.",
                     "As a birthday with a reminder one week before. You can change that per occasion afterwards."))
            }
        }
        .searchable(text: $search, prompt: tr("Name suchen", "Search name"))
        .scrollContentBackground(.hidden)
        .background(Theme.background)
    }

    private func row(_ contact: ContactBirthday) -> some View {
        Button {
            if picked.contains(contact.id) { picked.remove(contact.id) } else { picked.insert(contact.id) }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(contact.name).foregroundStyle(Theme.text)
                    Text(dayText(contact)).font(.app(.small)).foregroundStyle(Theme.muted)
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
        let month = OccasionFormat.monthNames[contact.month - 1]
        let base = tr("\(contact.day). \(month)", "\(month) \(contact.day)")
        return contact.year.map { tr("\(base) \($0)", "\(base), \($0)") } ?? base
    }

    private func message(_ text: String, id: String) -> some View {
        Text(text)
            .font(.app(.detail))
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
