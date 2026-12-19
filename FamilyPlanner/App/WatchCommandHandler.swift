import Foundation

/// Carries out what the watch asks for. The watch has no login of its own, so the phone does the saving.
@MainActor
struct WatchCommandHandler {
    /// Nil until the task list exists (for example before sign-in).
    let tasks: TasksViewModel?
    let inbox: InboxViewModel
    /// Nil until the shopping list exists (for example before sign-in).
    var shopping: ShoppingViewModel?
    /// Tells the person when a dictated text led to nothing, because the watch cannot know.
    var notifier: LocalNotifying = SystemNotifier()

    /// True if the request is done and can be forgotten; false if it has to be tried again later.
    func perform(_ command: WatchCommand) async -> Bool {
        switch command {
        case let .completeTask(id):
            guard let tasks else { return false }
            return await tasks.markDone(id: id)
        case let .putInBasket(id):
            guard let shopping else { return false }
            return await shopping.putInBasket(id: id)
        case let .suggestFromText(text):
            let handled = await inbox.suggest(fromText: text)
            if handled, inbox.lastTextResult == .nothingToDo {
                await notifier.notify(
                    title: "Diktat: nichts angelegt",
                    body: "„\(text.prefix(80))“ – darin steht keine Aufgabe und kein Termin. "
                        + "Mit Datum oder Uhrzeit klappt es."
                )
            }
            return handled
        }
    }
}
