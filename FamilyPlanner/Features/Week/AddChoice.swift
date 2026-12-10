import SwiftUI

/// The plus button of the week: an appointment, or a time away (holiday, trip).
struct AddChoice: ViewModifier {
    @ObservedObject var model: WeekViewModel
    @Binding var isPresented: Bool
    @Binding var absenceDate: Date?
    let addAppointment: () -> Void
    let date: Date

    func body(content: Content) -> some View {
        content
            .confirmationDialog("Hinzufügen", isPresented: $isPresented) {
                Button("Termin", action: addAppointment)
                    .accessibilityIdentifier("add-appointment")
                Button("Urlaub / Abwesenheit") { absenceDate = date }
                    .accessibilityIdentifier("add-absence")
                Button("Abbrechen", role: .cancel) {}
            }
            .sheet(item: Binding(
                get: { absenceDate.map { AbsenceTarget(date: $0) } },
                set: { if $0 == nil { absenceDate = nil } }
            )) { target in
                AbsenceFormSheet(model: model, defaultDate: target.date)
            }
    }
}
