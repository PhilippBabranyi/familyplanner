import Foundation

extension CustomListContent {
    /// The open items as new tasks ("3x Socken", for the person the item is for). Ticked items are left out.
    var openTaskDrafts: [TaskDraft] {
        items.filter { !$0.isDone }.map { item in
            let title = item.quantity.isEmpty ? item.name : "\(item.quantity) \(item.name)"
            return TaskDraft(id: nil, title: title, assigneeId: item.assigneeId, dueOn: nil, cashCents: nil)
        }
    }
}
