import SwiftUI

/// What opens for a way to school or back: the one day, or the times that are the same every week.
enum WaySheet: Identifiable, Equatable {
    case day(DayWay)
    case pickupRules
    case dropoffRules

    var id: String {
        switch self {
        case let .day(way): return way.id
        case .pickupRules: return "pickup-rules"
        case .dropoffRules: return "dropoff-rules"
        }
    }
}

extension View {
    /// Shows the sheets of the ways, the same on Home and in the week.
    func waySheets(_ sheet: Binding<WaySheet?>, model: WeekViewModel) -> some View {
        self.sheet(item: sheet) { shown in
            switch shown {
            case let .day(way): WayDaySheet(model: model, way: way) { sheet.wrappedValue = $0 }
            case .pickupRules: PickupSheet(model: model)
            case .dropoffRules: DropoffSheet(model: model)
            }
        }
    }
}

/// Everything about one way on one day: who, when, what to take along, and whether it takes place.
struct WayDaySheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var model: WeekViewModel
    let way: DayWay
    let openRules: (WaySheet) -> Void
    @State private var form: WayForm
    @State private var isSaving = false
    @State private var failure: String?

    init(model: WeekViewModel, way: DayWay, openRules: @escaping (WaySheet) -> Void) {
        self.model = model
        self.way = way
        self.openRules = openRules
        _form = State(initialValue: model.form(for: way))
    }

    var body: some View {
        NavigationStack {
            Form {
                if let failure {
                    Section { Text(failure).font(.app(.detail, .semibold)) }
                        .listRowBackground(Theme.surface)
                        .accessibilityIdentifier("way-error")
                }
                Section(dayTitle) {
                    Toggle(tr("Fällt an diesem Tag aus", "Cancelled on this day"), isOn: $form.isCancelled)
                        .accessibilityIdentifier("way-cancelled")
                }
                // The system makes the lines of a sheet that is not full height grey.
                .listRowBackground(Theme.surface)
                if !form.isCancelled {
                    Section(way.question) {
                        people
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                    Section {
                        DatePicker(tr("Uhrzeit", "Time"), selection: time, displayedComponents: .hourAndMinute)
                            .accessibilityIdentifier("way-time")
                    }
                    .listRowBackground(Theme.surface)
                    if way.direction == .pickup { bringSection.listRowBackground(Theme.surface) }
                }
                Section {
                    Button(way.direction == .pickup
                        ? tr("Regelzeiten und Ferien ändern", "Change regular times and holidays")
                        : tr("Regelzeiten ändern", "Change regular times")) {
                        openRules(way.direction == .pickup ? .pickupRules : .dropoffRules)
                    }
                    .accessibilityIdentifier("way-rules")
                }
                .listRowBackground(Theme.surface)
            }
            .softFormStyle()
            .navigationTitle(way.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("Abbrechen", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Sichern", "Save"), action: save)
                        .disabled(isSaving)
                        .accessibilityIdentifier("way-save")
                }
            }
        }
        .presentationDetents([.fraction(0.75), .large])
    }

    /// "Nur Dienstag, 24. November"
    private var dayTitle: String {
        guard let date = FormDates.date(fromISO: way.day) else { return tr("Nur an diesem Tag", "Only on this day") }
        let style = Date.FormatStyle(locale: LanguageManager.shared.language.locale).weekday(.wide).day().month(.wide)
        return "\(tr("Nur", "Only")) \(date.formatted(style))"
    }

    private var time: Binding<Date> {
        Binding(get: { FormDates.date(from: form.time) }, set: { form.time = FormDates.time(from: $0) })
    }

    // MARK: Who

    private var people: some View {
        HStack(spacing: 8) {
            ForEach(model.accounts) { member in
                PersonButton(name: member.name, isSelected: form.driver == member.id, identifier: member.name) {
                    form.driver = member.id
                }
            }
            PersonButton(name: nobody, isPerson: false, isSelected: form.driver == nil, identifier: "none") {
                form.driver = nil
            }
        }
    }

    /// Without an entry for the day the standing driver brings the child, if there is one.
    private var nobody: String {
        way.direction == .dropoff && model.dropoffDefaultDriver(child: way.child?.id) != nil
            ? tr("Wie üblich", "As usual") : tr("Niemand", "Nobody")
    }

    // MARK: What to take along

    private var bringSection: some View {
        let usual = model.usualNote(of: way)
        return Section {
            if !form.bringsNothing {
                TextField(tr("Zusätzlich an diesem Tag", "Extra on this day"), text: $form.extra)
                    .accessibilityIdentifier("way-bring")
            }
            if usual != nil || form.bringsNothing {
                Toggle(tr("Diesmal nichts mitnehmen", "Bring nothing this time"), isOn: $form.bringsNothing)
                    .accessibilityIdentifier("way-bring-nothing")
            }
        } header: {
            Text(tr("Mitnehmen", "Bring along"))
        } footer: {
            if let usual { Text("\(tr("Wie üblich", "As usual")): \(usual)") }
        }
    }

    private func save() {
        guard form != model.form(for: way) else { return dismiss() }
        isSaving = true
        Task {
            if await model.save(form, for: way) {
                Haptics.saved()
                dismiss()
            } else {
                failure = model.errorMessage
            }
            isSaving = false
        }
    }
}

/// A big button with a person, to choose who takes a way.
struct PersonButton: View {
    let name: String
    /// False for "Niemand": there is no picture of nobody.
    var isPerson = true
    let isSelected: Bool
    let identifier: String
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            VStack(spacing: 6) {
                if isPerson {
                    AssigneeBadge(assignee: name)
                } else {
                    Circle()
                        .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [3]))
                        .foregroundStyle(isSelected ? Theme.surface : Theme.muted)
                        .frame(width: 30, height: 30)
                }
                Text(name)
                    .font(.app(.detail, .semibold))
                    .foregroundStyle(isSelected ? Theme.surface : Theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 84)
            .background(
                isSelected ? Theme.accent : Theme.surface, in: Theme.card
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("way-person-\(identifier)")
    }
}
