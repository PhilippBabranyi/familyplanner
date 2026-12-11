import SwiftUI

/// The pickup of one day: time, who picks up, and a change for this day only (like one changed occurrence
/// of a series).
struct PickupCard: View {
    @ObservedObject var model: WeekViewModel
    let day: Weekday
    let child: PickupChild

    @State private var editsTime = false
    @State private var newTime = Date()
    @State private var editsBring = false
    @State private var newBring = ""

    private var plan: WeekPlan { model.shownWeekPlan(for: child.id) }
    private var time: TimeOfDay? { plan.pickupTime(on: day) }
    private var override: PickupOverride? { plan.overrideByDay[day] }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if let bring = plan.bringByDay[day] {
                Text("🎒 \(bring)")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("pickup-bring")
            }
            HStack(spacing: 8) {
                if time != nil { driverMenu }
                changeMenu
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(
            highlighted ? Theme.butter : Theme.surfaceAlt,
            in: RoundedRectangle(cornerRadius: 30, style: .continuous)
        )
        .sheet(isPresented: $editsTime) { timeSheet }
        .sheet(isPresented: $editsBring) { bringSheet }
    }

    private var highlighted: Bool { override != nil }

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemName: "clock")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Theme.text)
            VStack(alignment: .leading, spacing: 2) {
                Text(child.label.uppercased())
                    .font(.system(size: 11, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(Theme.muted)
                Text(time?.description ?? "Entfällt")
                    .font(Theme.display(26))
                    .foregroundStyle(Theme.text)
            }
            Spacer()
            if override != nil {
                Text("Nur an diesem Tag geändert")
                    .font(.system(size: 13, weight: .semibold))
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(Theme.text)
                    .frame(maxWidth: 120, alignment: .trailing)
            }
        }
    }

    /// Who picks up on this day. Nobody is entered by default; the morning push asks for it.
    private var driverMenu: some View {
        let name = model.driverName(on: day, child: child.id)
        let away = model.driverIsAway(on: day, child: child.id)
        return Menu {
            ForEach(model.accounts) { member in
                Button(member.name) {
                    Task { _ = await model.setPickupDriver(day: day, memberId: member.id, child: child.id) }
                }
            }
            if name != nil {
                Button("Niemand", role: .destructive) {
                    Task { _ = await model.setPickupDriver(day: day, memberId: nil, child: child.id) }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(name == nil || away ? Theme.pickupOpen : AssigneePalette.color(for: name))
                    .frame(width: 10, height: 10)
                Text(driverText(name: name, away: away))
                Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
            }
            .chip()
        }
        .accessibilityIdentifier("pickup-driver")
    }

    private func driverText(name: String?, away: Bool) -> String {
        guard let name else { return "Wer holt ab?" }
        return away ? "\(name) ist abwesend · wer holt ab?" : "\(name) holt ab"
    }

    private var changeMenu: some View {
        Menu {
            Button("Zeit nur an diesem Tag ändern") {
                newTime = FormDates.date(from: time ?? .at(15, 20))
                editsTime = true
            }
            if time != nil {
                Button("Pickup entfällt an diesem Tag") { apply(.cancelled) }
            }
            if override != nil {
                Button("Auf normale Zeit zurücksetzen") { apply(nil) }
            }
            Button("Zusätzlich mitnehmen (nur dieser Tag)") {
                let dayText = FormDates.iso(model.shownDate(of: day))
                newBring = model.calendarData(for: child.id).pickupNoteOverrides[dayText] ?? ""
                editsBring = true
            }
            if plan.bringByDay[day] != nil {
                Button("Heute nichts mitnehmen") {
                    Task { _ = await model.setBringNote(day: day, note: "", child: child.id) }
                }
            }
            if plan.bringChangedDays.contains(day) {
                Button("Mitnehmen wie üblich") {
                    Task { _ = await model.setBringNote(day: day, note: nil, child: child.id) }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "calendar.badge.clock")
                Text("Nur dieser Tag")
                Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
            }
            .chip()
        }
        .accessibilityIdentifier("pickup-override")
    }

    private var timeSheet: some View {
        NavigationStack {
            Form {
                DatePicker(child.label, selection: $newTime, displayedComponents: .hourAndMinute)
                    .accessibilityIdentifier("override-time")
            }
            .softFormStyle()
            .navigationTitle("Nur an diesem Tag")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { editsTime = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        editsTime = false
                        apply(.time(FormDates.time(from: newTime)))
                    }
                    .accessibilityIdentifier("override-save")
                }
            }
        }
        .presentationDetents([.medium])
    }

    private var bringSheet: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Was mitnehmen?", text: $newBring)
                        .accessibilityIdentifier("bring-text")
                } footer: {
                    Text("Wird nur an diesem Tag zum üblichen Hinweis ergänzt. Leer lassen entfernt die Ergänzung.")
                }
            }
            .softFormStyle()
            .navigationTitle("Mitnehmen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { editsBring = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        editsBring = false
                        let text = newBring.trimmingCharacters(in: .whitespacesAndNewlines)
                        let note: String? = text.isEmpty ? nil : text
                        Task { _ = await model.setBringNote(day: day, note: note, child: child.id) }
                    }
                    .accessibilityIdentifier("bring-save")
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func apply(_ change: PickupOverride?) {
        Task { _ = await model.setPickupOverride(day: day, override: change, child: child.id) }
    }
}

private extension View {
    func chip() -> some View {
        font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Theme.surface, in: Capsule())
    }
}
