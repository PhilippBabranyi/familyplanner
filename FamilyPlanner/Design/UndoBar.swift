import SwiftUI

/// "„Zahnarzt" gelöscht  Rückgängig". Stands above the menu for a few seconds after something was deleted.
struct UndoBar: View {
    let title: String
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text(tr("„\(title)“ gelöscht", "“\(title)” deleted"))
                .font(.app(.detail))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
            Spacer(minLength: 8)
            Button(action: onUndo) {
                Text(tr("Rückgängig", "Undo"))
                    .font(.app(.detail, .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("undo-button")
        }
        .padding(.horizontal, 18)
        .frame(height: 52)
        .background(Theme.surface, in: Capsule())
        .shadow(color: Theme.shadow, radius: 8, y: 2)
        .padding(.horizontal, BottomBar.margin)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("undo-bar")
    }
}

/// The offer to take back what was deleted. It is drawn once for the whole app, so it works the same on every page and
/// is still there when one goes to another page.
struct UndoOverlay: View {
    @ObservedObject var week: WeekViewModel
    @ObservedObject var tasks: TasksViewModel
    @ObservedObject var lists: ListsViewModel
    @ObservedObject var occasions: OccasionsModel
    /// An open list has its field above the menu; the offer stands above that.
    let isAboveField: Bool

    /// The offer goes away after this many seconds. A UI test on a slow machine needs longer for its next tap.
    static let seconds: Double = ProcessInfo.processInfo.arguments.contains("-uitesting") ? 30 : 7

    private var all: [any UndoOffering] { [week, tasks, lists, occasions] }
    private var current: (any UndoOffering)? { all.first { $0.undoOffer != nil } }

    var body: some View {
        ZStack(alignment: .bottom) {
            if let current, let title = current.undoOffer {
                UndoBar(title: title) { Task { _ = await current.undoDelete() } }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: title) {
                        try? await Task.sleep(for: .seconds(Self.seconds))
                        if !Task.isCancelled { current.dismissUndo() }
                    }
            }
        }
        .padding(.bottom, BottomBar.bottom + BottomBar.height + 10 + (isAboveField ? 62 : 0))
        .frame(maxHeight: .infinity, alignment: .bottom)
        .animation(.easeOut(duration: 0.2), value: current?.undoOffer)
        // Only what was deleted last can be taken back.
        .onChange(of: all.map { $0.undoOffer }) { before, now in
            guard let latest = now.indices.first(where: { now[$0] != nil && now[$0] != before[$0] }) else { return }
            for index in all.indices where index != latest { all[index].dismissUndo() }
        }
    }
}
