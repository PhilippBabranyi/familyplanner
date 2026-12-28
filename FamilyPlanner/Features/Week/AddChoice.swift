import SwiftUI

/// The entries of the plus menu, the same on every page that shows it.
struct AddMenu {
    /// The day a new appointment or time away starts with.
    let date: Date
    let addAppointment: () -> Void
    let addTask: () -> Void
}

extension View {
    /// The plus with its menu: an appointment, a task, or a time away (holiday, trip).
    func addChoice(model: WeekViewModel, menu: AddMenu) -> some View {
        modifier(AddChoice(model: model, menu: menu))
    }
}

struct AddChoice: ViewModifier {
    @ObservedObject var model: WeekViewModel
    let menu: AddMenu
    @State private var absenceDate: Date?

    func body(content: Content) -> some View {
        content
            .addButtonPlace {
                // A menu on the button itself, so that it opens right there and not at the top of the screen.
                Menu {
                    Button("Termin", systemImage: "calendar", action: menu.addAppointment)
                        .accessibilityIdentifier("add-appointment")
                    Button("Aufgabe", systemImage: "checkmark.square", action: menu.addTask)
                        .accessibilityIdentifier("add-task-from-menu")
                    Button("Urlaub / Abwesenheit", systemImage: "airplane") { absenceDate = menu.date }
                        .accessibilityIdentifier("add-absence")
                } label: {
                    AddButtonLabel()
                }
                .accessibilityLabel("Neu")
                .accessibilityIdentifier("add-item")
            }
            .sheet(item: Binding(
                get: { absenceDate.map { AbsenceTarget(date: $0) } },
                set: { if $0 == nil { absenceDate = nil } }
            )) { target in
                AbsenceFormSheet(model: model, defaultDate: target.date)
            }
    }
}
