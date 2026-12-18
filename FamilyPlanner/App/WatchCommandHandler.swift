import Foundation

/// Carries out what the watch asks for. The watch has no login of its own, so the phone does the saving.
@MainActor
struct WatchCommandHandler {
    /// Nil until the task list exists (for example before sign-in).
    let tasks: TasksViewModel?
    let inbox: InboxViewModel
    /// Nil until the shopping list exists (for example before sign-in).
    var shopping: ShoppingViewModel?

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
            return await inbox.suggest(fromText: text)
        }
    }
}
