import SwiftUI

/// The screens of the watch: today, the week, one day of the week, the shopping list.
enum WatchRoute: Hashable {
    case week
    case day(Int)
    case shopping
}

struct TodayView: View {
    @ObservedObject var store: WatchStore
    @State private var path: [WatchRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if let snapshot = store.snapshot, let today = snapshot.dayForToday(now: Date()) {
                    WatchScreen(store: store, leading: .week({ path = [.week] })) {
                        VStack(alignment: .leading, spacing: 6) {
                            DayContent(
                                snapshot: today.day, store: store, canTick: today.offset == 0, madeAt: snapshot.madeAt
                            )
                            if let shopping = snapshot.shopping {
                                ShoppingEntryCard(count: shopping.count) { path.append(.shopping) }
                            }
                        }
                    }
                } else {
                    Text(store.snapshot == nil
                         ? "Öffne den Familienplaner auf dem iPhone, dann erscheint hier der Tag."
                         : "Der Stand ist zu alt. Öffne den Familienplaner auf dem iPhone.")
                        .font(.footnote)
                        .foregroundStyle(WatchTheme.muted)
                        .multilineTextAlignment(.center)
                        .padding()
                        .containerBackground(WatchTheme.screen, for: .navigation)
                }
            }
            .navigationDestination(for: WatchRoute.self) { route in
                destination(route)
            }
        }
    }

    @ViewBuilder
    private func destination(_ route: WatchRoute) -> some View {
        // The days after today: if the phone app was not opened for a while, the first days of the week have passed.
        let skipped = store.snapshot?.dayForToday(now: Date())?.offset ?? 0
        let days = Array((store.snapshot?.days ?? []).dropFirst(skipped))
        switch route {
        case .week:
            WatchScreen(store: store, leading: .home({ path = [] })) {
                WeekOverview(days: days) { path.append(.day($0)) }
            }
        case .shopping:
            WatchScreen(store: store, leading: .home({ path = [] })) {
                ShoppingWatchView(lines: store.snapshot?.shopping ?? []) { store.buy(shoppingId: $0) }
            }
        case let .day(index):
            if days.indices.contains(index) {
                WatchScreen(store: store, leading: .home({ path = [] })) {
                    DayContent(snapshot: days[index], store: nil, canTick: false, madeAt: nil)
                }
            }
        }
    }
}
