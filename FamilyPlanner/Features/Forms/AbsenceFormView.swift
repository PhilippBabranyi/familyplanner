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
    @State private var affectedTasks: [AffectedTask] = []
    @State private var decisions: [String: AbsenceDecision] = [:]
    @State private var taskDecisions: [String: TaskDecision] = [:]
    @State private var isSaving = false
    /// After a new trip is saved: the offer of a packing list, with the lists that can be copied.
    @State private var offerPacking = false
    @State private var templates: [CustomList] = []
    private let isNew: Bool

    /// `existing` is the absence to change; nil makes a new one on `defaultDate`.
    init(model: WeekViewModel, defaultDate: Date, existing: Absence? = nil) {
        self.model = model
        self.defaultDate = defaultDate
        isNew = existing == nil
        let day = FormDates.iso(defaultDate)
        _draft = State(initialValue: existing.map(AbsenceDraft.init)
            ?? AbsenceDraft(label: "Urlaub", startsOn: day, endsOn: day))
        _wholeFamily = State(initialValue: existing?.people.isEmpty ?? true)
    }

    var body: some View {
        NavigationStack {
            Group {
                if let affected {
                    AffectedAppointmentsList(
                        items: affected, tasks: affectedTasks, decisions: $decisions, taskDecisions: $taskDecisions
                    )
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
                    Button(affected == nil ? "Weiter" : "Sichern") { next() }
                        .disabled(!canContinue || isSaving)
                        .accessibilityIdentifier("absence-save")
                }
            }
        }
        .task { members = await model.members() }
        .confirmationDialog("Packliste anlegen?", isPresented: $offerPacking, titleVisibility: .visible) {
            Button("Neue Packliste") { makePackingList(copying: nil) }
                .accessibilityIdentifier("packing-new")
            ForEach(templates) { list in
                Button("Kopie von \(list.name)") { makePackingList(copying: list) }
            }
            Button("Nein, danke", role: .cancel) { dismiss() }
                .accessibilityIdentifier("packing-no")
        } message: {
            Text("Es wird „\(PackingList.name(forTrip: draft.label))“ angelegt.")
        }
    }

    private func makePackingList(copying template: CustomList?) {
        let label = draft.label
        Task {
            await model.createPackingList(forTrip: label, copying: template)
            dismiss()
        }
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
            if let hint = model.holidayHint(for: draft) {
                Section {
                    Text(hint)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                        .accessibilityIdentifier("absence-holiday-hint")
                }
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
            if let id = draft.id {
                Section {
                    DestructiveRow(
                        title: "Abwesenheit löschen", identifier: "absence-delete",
                        confirmation: "Diese Abwesenheit löschen?"
                    ) {
                        if await model.deleteAbsence(id: id) { dismiss() }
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
        guard affected == nil else { return save() }
        isSaving = true
        Task {
            let found = model.affectedAppointments(by: draft)
            let tasks = await model.affectedTasks(by: draft)
            isSaving = false
            if found.isEmpty, tasks.isEmpty { return save() }
            decisions = Dictionary(uniqueKeysWithValues: found.map { ($0.id, AbsenceDecision.cancel) })
            taskDecisions = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, TaskDecision.moveToReturn) })
            affectedTasks = tasks
            affected = found
        }
    }

    private func save() {
        isSaving = true
        Task {
            if await model.saveAbsence(draft, decisions: decisions, taskDecisions: taskDecisions) {
                Haptics.saved()
                if isNew {
                    templates = await model.packingTemplates()
                    offerPacking = true
                } else {
                    dismiss()
                }
            }
            isSaving = false
        }
    }
}

/// One line per appointment in the time away: it stays, is marked as cancelled, or is deleted.
private struct AffectedAppointmentsList: View {
    let items: [AffectedAppointment]
    let tasks: [AffectedTask]
    @Binding var decisions: [String: AbsenceDecision]
    @Binding var taskDecisions: [String: TaskDecision]

    var body: some View {
        Form {
            Section {
                Text("Diese Termine und Aufgaben liegen in der Abwesenheit. Entscheide für jeden einzeln.")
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
            ForEach(tasks) { task in
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Aufgabe: \(task.title) · bis \(Self.dayText(task.dueOn))")
                            .font(.system(size: 15, weight: .semibold))
                        Picker("Entscheidung", selection: binding(for: task)) {
                            Text("Bleibt").tag(TaskDecision.keep)
                            Text("Nach der Rückkehr").tag(TaskDecision.moveToReturn)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }
                }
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

    private func binding(for task: AffectedTask) -> Binding<TaskDecision> {
        Binding(
            get: { taskDecisions[task.id] ?? .keep },
            set: { taskDecisions[task.id] = $0 }
        )
    }

    private func binding(for appointment: AffectedAppointment) -> Binding<AbsenceDecision> {
        Binding(
            get: { decisions[appointment.id] ?? .keep },
            set: { decisions[appointment.id] = $0 }
        )
    }

    private func setAll(_ decision: AbsenceDecision) {
        decisions = Dictionary(uniqueKeysWithValues: items.map { ($0.id, decision) })
        taskDecisions = Dictionary(
            uniqueKeysWithValues: tasks.map { ($0.id, decision == .keep ? TaskDecision.keep : .moveToReturn) }
        )
    }

    private static func dayText(_ iso: String) -> String {
        guard let date = FormDates.date(fromISO: iso) else { return iso }
        let style = Date.FormatStyle(locale: Locale(identifier: "de_DE"))
            .weekday(.abbreviated).day().month(.abbreviated)
        return date.formatted(style)
    }
}
