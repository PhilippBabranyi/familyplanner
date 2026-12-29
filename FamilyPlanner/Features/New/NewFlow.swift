import SwiftUI

/// The plus was tapped. A new appointment or a time away begins with this day.
struct NewTarget: Identifiable {
    let id = UUID()
    let date: Date
}

/// Everything that follows a tap on the plus: the choice, and then the form of what was chosen. The form opens when the
/// choice has gone, because iOS shows one sheet at a time.
struct NewFlow: ViewModifier {
    @Binding var target: NewTarget?
    let inbox: InboxViewModel
    let tasks: TasksViewModel
    let week: WeekViewModel
    let occasions: OccasionsModel
    /// Opens the page of the lists, ready to type the name of a new one.
    let nameNewList: () -> Void
    let openSuggestions: () -> Void

    @State private var next: (() -> Void)?
    @State private var task: TaskEditorTarget?
    @State private var item: ItemEditorTarget?
    @State private var absence: AbsenceTarget?
    @State private var occasion: OccasionEditorTarget?

    func body(content: Content) -> some View {
        content
            .sheet(item: $target, onDismiss: goOn) { target in
                NewSheet(
                    inbox: inbox,
                    choose: { choice in leave(for: { open(choice, on: target.date) }) },
                    showSuggestions: { leave(for: openSuggestions) }
                )
            }
            .sheet(
                item: $task,
                // Home and the week show the tasks too.
                onDismiss: { Task { await week.load() } },
                content: { TaskFormSheet(model: tasks, target: $0, today: week.today) }
            )
            .sheet(item: $item) { ItemFormSheet(model: week, target: $0) }
            .sheet(item: $absence) { AbsenceFormSheet(model: week, defaultDate: $0.date) }
            .sheet(item: $occasion) { OccasionFormSheet(model: occasions, target: $0) }
    }

    private func leave(for step: @escaping () -> Void) {
        next = step
        target = nil
    }

    private func goOn() {
        next?()
        next = nil
    }

    private func open(_ choice: NewChoice, on date: Date) {
        switch choice {
        case .appointment: item = ItemEditorTarget(item: nil, defaultDate: date)
        case .task: task = TaskEditorTarget(task: nil)
        case .list: nameNewList()
        case .absence: absence = AbsenceTarget(date: date)
        case .occasion: occasion = OccasionEditorTarget(occasion: nil)
        }
    }
}
