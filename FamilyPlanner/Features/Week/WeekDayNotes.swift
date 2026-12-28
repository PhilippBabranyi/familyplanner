import SwiftUI

/// "Ferien: Winterferien · keine Abholung", shown on a day inside the holidays.
struct HolidayChip: View {
    let name: String

    var body: some View {
        Text("Ferien: \(name) · keine Abholung")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(Theme.sage, in: Capsule())
    }
}

/// "Urlaub: Alex, Sam", shown on a day inside an absence. A tap or a long press offers to change or delete it.
struct AbsenceChip: View {
    let title: String
    let names: String
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        Text(names.isEmpty ? title : "\(title): \(names)")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(Theme.butter, in: Capsule())
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .onTapGesture(perform: onEdit)
            .contextMenu {
                Button("Bearbeiten", systemImage: "pencil", action: onEdit)
                Button("Löschen", systemImage: "trash", role: .destructive, action: onDelete)
            }
            .accessibilityIdentifier("absence-chip")
    }
}

/// What a day without any entry says.
struct EmptyDayText: View {
    var body: some View {
        Text(EmptyTexts.emptyDay)
            .font(.system(size: 15))
            .foregroundStyle(Theme.muted)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 90)
            .accessibilityIdentifier("week-empty-day")
    }
}

/// The notes of a day: the holiday and the absences (a long press on an absence deletes it).
struct DayChips: View {
    @ObservedObject var model: WeekViewModel
    let plan: WeekPlan
    let day: Weekday
    @State private var people: [Member] = []
    @State private var editing: Absence?
    @State private var deleting: Absence?

    var body: some View {
        Group {
            if let holiday = plan.holidays[day] {
                HolidayChip(name: holiday)
            }
            ForEach(plan.absences[day] ?? []) { absence in
                AbsenceChip(
                    title: absence.title, names: names(of: absence),
                    onEdit: { editing = absence }, onDelete: { deleting = absence }
                )
            }
        }
        .task { people = await model.members() }
        .sheet(item: $editing) { absence in
            AbsenceFormSheet(
                model: model, defaultDate: FormDates.date(fromISO: absence.startsOn) ?? Date(), existing: absence
            )
        }
        .confirmDelete(
            $deleting, title: "Abwesenheit löschen?", name: { $0.title },
            onDelete: { absence in Task { _ = await model.deleteAbsence(id: absence.id) } }
        )
    }

    /// "Alex, Sam", or empty for the whole family.
    private func names(of absence: Absence) -> String {
        absence.people
            .compactMap { id in people.first { $0.id.caseInsensitiveCompare(id) == .orderedSame }?.name }
            .sorted().joined(separator: ", ")
    }
}
