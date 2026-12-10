import SwiftUI

/// "Ferien: Winterferien · kein Pickup", shown on a day inside the holidays.
struct HolidayChip: View {
    let name: String

    var body: some View {
        Text("Ferien: \(name) · kein Pickup")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(Theme.sage, in: Capsule())
    }
}

/// "Urlaub: Alex, Sam", shown on a day inside an absence. A long press offers to delete the absence.
struct AbsenceChip: View {
    let title: String
    let names: String
    let onDelete: () -> Void

    var body: some View {
        Text(names.isEmpty ? title : "\(title): \(names)")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(Theme.butter, in: Capsule())
            .contextMenu {
                Button("Abwesenheit löschen", systemImage: "trash", role: .destructive, action: onDelete)
            }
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

    var body: some View {
        Group {
            if let holiday = plan.holidays[day] {
                HolidayChip(name: holiday)
            }
            ForEach(plan.absences[day] ?? []) { absence in
                AbsenceChip(title: absence.title, names: names(of: absence)) {
                    Task { _ = await model.deleteAbsence(id: absence.id) }
                }
            }
        }
        .task { people = await model.members() }
    }

    /// "Alex, Sam", or empty for the whole family.
    private func names(of absence: Absence) -> String {
        absence.people
            .compactMap { id in people.first { $0.id.caseInsensitiveCompare(id) == .orderedSame }?.name }
            .sorted().joined(separator: ", ")
    }
}
