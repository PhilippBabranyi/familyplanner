import SwiftUI

/// The drop-off cards of a day: one per child that has a drop-off (or a changed one) on that day.
struct DropoffCards: View {
    @ObservedObject var model: WeekViewModel
    let day: Weekday

    var body: some View {
        ForEach(model.children) { child in
            let plan = model.shownDropoffPlan(for: child.id)
            if plan.pickupTime(on: day) != nil || plan.overrideByDay[day] != nil {
                DropoffCard(model: model, day: day, child: child)
            }
        }
    }
}

/// The round button in the week header that opens the drop-off settings.
struct DropoffHeaderButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "figure.walk")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.text)
                .frame(width: 40, height: 40)
                .background(Theme.surface, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Wegbringen")
        .accessibilityIdentifier("open-dropoffs")
    }
}

/// The drop-off of one day: time, who brings the child, and a change for this day only.
struct DropoffCard: View {
    @ObservedObject var model: WeekViewModel
    let day: Weekday
    let child: PickupChild

    @State private var editsTime = false
    @State private var newTime = Date()

    private var plan: WeekPlan { model.shownDropoffPlan(for: child.id) }
    private var time: TimeOfDay? { plan.pickupTime(on: day) }
    private var override: PickupOverride? { plan.overrideByDay[day] }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            HStack(spacing: 8) {
                if time != nil { driverMenu }
                changeMenu
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(
            override != nil ? Theme.butter : Theme.surfaceAlt,
            in: RoundedRectangle(cornerRadius: 30, style: .continuous)
        )
        .sheet(isPresented: $editsTime) { timeSheet }
        .accessibilityIdentifier("dropoff-card")
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemName: "figure.walk")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Theme.text)
            VStack(alignment: .leading, spacing: 2) {
                Text(DropoffPlan.label(of: child).uppercased())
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

    /// Who brings the child on this day. Without an entry the standing driver counts.
    private var driverMenu: some View {
        let name = model.dropoffDriverName(on: day, child: child.id)
        let away = model.dropoffDriverIsAway(on: day, child: child.id)
        return Menu {
            ForEach(model.accounts) { member in
                Button(member.name) {
                    Task { _ = await model.setDropoffDriver(day: day, memberId: member.id, child: child.id) }
                }
            }
            Button("Wie üblich") {
                Task { _ = await model.setDropoffDriver(day: day, memberId: nil, child: child.id) }
            }
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(name == nil || away ? Theme.pickupOpen : AssigneePalette.color(for: name))
                    .frame(width: 10, height: 10)
                Text(driverText(name: name, away: away))
                Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
            }
            .dropoffChip()
        }
        .accessibilityIdentifier("dropoff-driver")
    }

    private func driverText(name: String?, away: Bool) -> String {
        guard let name else { return "Wer bringt weg?" }
        return away ? "\(name) ist abwesend · wer bringt weg?" : "\(name) bringt weg"
    }

    private var changeMenu: some View {
        Menu {
            Button("Zeit nur an diesem Tag ändern") {
                newTime = FormDates.date(from: time ?? DropoffData.standardTime)
                editsTime = true
            }
            if time != nil {
                Button("Wegbringen entfällt an diesem Tag") { apply(.cancelled) }
            }
            if override != nil {
                Button("Auf normale Zeit zurücksetzen") { apply(nil) }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "calendar.badge.clock")
                Text("Nur dieser Tag")
                Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
            }
            .dropoffChip()
        }
        .accessibilityIdentifier("dropoff-override")
    }

    private var timeSheet: some View {
        NavigationStack {
            Form {
                DatePicker(DropoffPlan.label(of: child), selection: $newTime, displayedComponents: .hourAndMinute)
                    .accessibilityIdentifier("dropoff-override-time")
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
                    .accessibilityIdentifier("dropoff-override-save")
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func apply(_ change: PickupOverride?) {
        Task { _ = await model.setDropoffOverride(day: day, override: change, child: child.id) }
    }
}

private extension View {
    func dropoffChip() -> some View {
        font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Theme.surface, in: Capsule())
    }
}
