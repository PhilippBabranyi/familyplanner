import SwiftUI

extension View {
    /// The plus button of the week: an appointment, or a time away (holiday, trip).
    func addChoice(model: WeekViewModel, date: Date, addAppointment: @escaping () -> Void) -> some View {
        modifier(AddChoice(model: model, date: date, addAppointment: addAppointment))
    }
}

struct AddChoice: ViewModifier {
    @ObservedObject var model: WeekViewModel
    let date: Date
    let addAppointment: () -> Void
    @State private var isPresented = false
    @State private var absenceDate: Date?

    func body(content: Content) -> some View {
        content
            .addButton(identifier: "add-item") { isPresented = true }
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
