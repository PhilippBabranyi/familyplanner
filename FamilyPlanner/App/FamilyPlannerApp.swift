import Supabase
import SwiftUI

@main
struct FamilyPlannerApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var auth: AuthModel
    private let dataSource: FamilyDataSource
    private let now: Date

    init() {
        if ProcessInfo.processInfo.arguments.contains("-uitesting") {
            _auth = StateObject(wrappedValue: AuthModel(backend: DemoAuthBackend()))
            dataSource = DemoDataSource()
            // UI tests run on the demo week: Tuesday, 24 November 2026.
            now = WeekBuilder.date(fromISO: "2026-11-24", calendar: WeekBuilder.calendar()) ?? Date()
            // Every UI test starts in German, so a test that switches the language cannot leak into the next.
            LanguageManager.shared.language = .de
        } else {
            CrashReporting.start()
            let client = SupabaseClient(
                supabaseURL: AppConfig.supabaseURL,
                supabaseKey: AppConfig.supabasePublishableKey,
                options: SupabaseClientOptions(global: .init(
                    session: OfflineFallbackProtocol.makeSession(databaseHost: AppConfig.supabaseURL.host)
                ))
            )
            let authModel = AuthModel(backend: SupabaseAuthBackend(client: client))
            _auth = StateObject(wrappedValue: authModel)
            let source = SupabaseDataSource(client: client)
            dataSource = source
            now = Date()
            BackgroundRefresh.commandDrain = { await BackgroundRefresh.drainCommands(auth: authModel, source: source) }
            BackgroundRefresh.handler = { await BackgroundRefresh.refresh(auth: authModel, source: source) }
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView(auth: auth, dataSource: dataSource, now: now)
        }
    }
}
