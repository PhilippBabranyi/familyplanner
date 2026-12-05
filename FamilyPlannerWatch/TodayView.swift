import SwiftUI

/// The three screens of the watch: today, the week, one day of the week.
enum WatchRoute: Hashable {
    case week
    case day(Int)
}

struct TodayView: View {
    @ObservedObject var store: WatchStore
    @State private var path: [WatchRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if let snapshot = store.snapshot {
                    WatchScreen(store: store, leading: .week({ path = [.week] })) {
                        DayContent(snapshot: snapshot, store: store, canTick: true)
                    }
                } else {
                    Text("Öffne den Familienplaner auf dem iPhone, dann erscheint hier der Tag.")
                        .font(.footnote)
                        .foregroundStyle(WatchTheme.muted)
                        .multilineTextAlignment(.center)
                        .padding()
                        .containerBackground(WatchTheme.background, for: .navigation)
                }
            }
            .navigationDestination(for: WatchRoute.self) { route in
                destination(route)
            }
        }
    }

    @ViewBuilder
    private func destination(_ route: WatchRoute) -> some View {
        let days = store.snapshot?.days ?? []
        switch route {
        case .week:
            WatchScreen(store: store, leading: .home({ path = [] })) {
                WeekOverview(days: days) { path.append(.day($0)) }
            }
        case let .day(index):
            if days.indices.contains(index) {
                WatchScreen(store: store, leading: .home({ path = [] })) {
                    DayContent(snapshot: days[index], store: nil, canTick: false)
                }
            }
        }
    }
}
