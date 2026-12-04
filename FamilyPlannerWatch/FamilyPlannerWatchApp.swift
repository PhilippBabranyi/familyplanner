import SwiftUI

@main
struct FamilyPlannerWatchApp: App {
    @StateObject private var store = WatchStore()

    var body: some Scene {
        WindowGroup {
            TodayView(store: store)
        }
    }
}
