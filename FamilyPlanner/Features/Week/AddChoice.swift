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
    @State private var absenceDate: Date?

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottomTrailing) {
                // A menu on the button itself, so that it opens right there and not at the top of the screen.
                Menu {
                    Button("Termin", systemImage: "calendar", action: addAppointment)
                        .accessibilityIdentifier("add-appointment")
                    Button("Urlaub / Abwesenheit", systemImage: "airplane") { absenceDate = date }
                        .accessibilityIdentifier("add-absence")
                } label: {
                    AddButtonLabel()
                }
                .accessibilityLabel("Neu")
                .accessibilityIdentifier("add-item")
                .padding(.trailing, 20)
                .padding(.bottom, 96)
            }
            .sheet(item: Binding(
                get: { absenceDate.map { AbsenceTarget(date: $0) } },
                set: { if $0 == nil { absenceDate = nil } }
            )) { target in
                AbsenceFormSheet(model: model, defaultDate: target.date)
            }
    }
}
