import SwiftUI

/// Sheet for a time away: who, from when to when. If appointments fall into that time, a second step asks what
/// to do with each of them before anything is saved.
struct AbsenceFormSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var model: WeekViewModel
    let defaultDate: Date

    @State private var members: [Member] = []
    @State private var draft: AbsenceDraft
    @State private var wholeFamily = true
    @State private var affected: [AffectedAppointment]?
    @State private var decisions: [String: AbsenceDecision] = [:]
    @State private var isSaving = false

    /// `existing` is the absence to change; nil makes a new one on `defaultDate`.
    init(model: WeekViewModel, defaultDate: Date, existing: Absence? = nil) {
        self.model = model
        self.defaultDate = defaultDate
        let day = FormDates.iso(defaultDate)
        _draft = State(initialValue: existing.map(AbsenceDraft.init)
            ?? AbsenceDraft(label: "Urlaub", startsOn: day, endsOn: day))
        _wholeFamily = State(initialValue: existing?.people.isEmpty ?? true)
    }

    var body: some View {
        NavigationStack {
            Group {
                if let affected {
                    AffectedAppointmentsList(items: affected, decisions: $decisions)
                } else {
                    form
                }
            }
            .softFormStyle()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(affected == nil ? "Abbrechen" : "Zurück") {
                        if affected == nil { dismiss() } else { affected = nil }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(affected == nil ? "Weiter" : "Speichern") { next() }
                        .disabled(!canContinue || isSaving)
                        .accessibilityIdentifier("absence-save")
                }
            }
        }
        .task { members = await model.members() }
    }

    private var title: String {
        if affected != nil { return "Was passiert mit den Terminen?" }
        return draft.id == nil ? "Abwesenheit" : "Abwesenheit bearbeiten"
    }

    private var canContinue: Bool {
        draft.isValid && (wholeFamily || !draft.people.isEmpty)
    }

    private var form: some View {
        Form {
            Section {
                TextField("Wofür (z. B. Urlaub)", text: $draft.label)
                DatePicker("Von", selection: binding(\.startsOn), displayedComponents: .date)
                DatePicker("Bis", selection: binding(\.endsOn), in: firstDay..., displayedComponents: .date)
            }
            Section("Wer ist weg?") {
                Toggle("Ganze Familie", isOn: $wholeFamily)
                    .onChange(of: wholeFamily) { _, whole in if whole { draft.people = [] } }
                if !wholeFamily {
                    ForEach(members) { member in
                        Button {
                            toggle(member)
                        } label: {
                            HStack {
                                Text(member.name).foregroundStyle(Theme.text)
                                Spacer()
                                if draft.people.contains(member.id) {
                                    Image(systemName: "checkmark").foregroundStyle(Theme.accent)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var firstDay: Date { FormDates.date(fromISO: draft.startsOn) ?? defaultDate }

    private func toggle(_ member: Member) {
        if draft.people.contains(member.id) {
            draft.people.remove(member.id)
        } else {
            draft.people.insert(member.id)
        }
    }

    private func binding(_ keyPath: WritableKeyPath<AbsenceDraft, String>) -> Binding<Date> {
        Binding(
            get: { FormDates.date(fromISO: draft[keyPath: keyPath]) ?? defaultDate },
            set: {
                draft[keyPath: keyPath] = FormDates.iso($0)
                if draft.endsOn < draft.startsOn { draft.endsOn = draft.startsOn }
            }
        )
    }

    private func next() {
        if affected == nil {
            let found = model.affectedAppointments(by: draft)
            if found.isEmpty { save() } else {
                decisions = Dictionary(uniqueKeysWithValues: found.map { ($0.id, AbsenceDecision.cancel) })
                affected = found
            }
        } else {
            save()
        }
    }

    private func save() {
        isSaving = true
        Task {
            if await model.saveAbsence(draft, decisions: decisions) {
                Haptics.saved()
                dismiss()
            }
            isSaving = false
        }
    }
}

/// One line per appointment in the time away: it stays, is marked as cancelled, or is deleted.
private struct AffectedAppointmentsList: View {
    let items: [AffectedAppointment]
    @Binding var decisions: [String: AbsenceDecision]

    var body: some View {
        Form {
            Section {
                Text("Diese Termine liegen in der Abwesenheit. Entscheide für jeden einzeln.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
                HStack {
                    Button("Alle ausgefallen") { setAll(.cancel) }
                    Spacer()
                    Button("Alle bleiben") { setAll(.keep) }
                }
                .buttonStyle(.borderless)
                .font(.system(size: 13, weight: .semibold))
            }
            ForEach(items) { appointment in
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        let when = "\(Self.dayText(appointment.day)), \(appointment.time.description)"
                        Text("\(appointment.title) · \(when)")
                            .font(.system(size: 15, weight: .semibold))
                        Picker("Entscheidung", selection: binding(for: appointment)) {
                            Text("Bleibt").tag(AbsenceDecision.keep)
                            Text("Ausgefallen").tag(AbsenceDecision.cancel)
                            if !appointment.isSeries { Text("Löschen").tag(AbsenceDecision.delete) }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }
                }
            }
        }
    }

    private func binding(for appointment: AffectedAppointment) -> Binding<AbsenceDecision> {
        Binding(
            get: { decisions[appointment.id] ?? .keep },
            set: { decisions[appointment.id] = $0 }
        )
    }

    private func setAll(_ decision: AbsenceDecision) {
        decisions = Dictionary(uniqueKeysWithValues: items.map { ($0.id, decision) })
    }

    private static func dayText(_ iso: String) -> String {
        guard let date = FormDates.date(fromISO: iso) else { return iso }
        let style = Date.FormatStyle(locale: Locale(identifier: "de_DE"))
            .weekday(.abbreviated).day().month(.abbreviated)
        return date.formatted(style)
    }
}
