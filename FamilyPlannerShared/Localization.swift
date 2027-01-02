import Foundation

/// The language the app shows. Stored on the device, so each phone keeps its own choice.
enum AppLanguage: String, CaseIterable, Identifiable {
    case de
    case en

    var id: String { rawValue }

    /// The short label on the switch.
    var short: String { self == .de ? "DE" : "EN" }

    /// For date and number formatting in the chosen language.
    var locale: Locale { Locale(identifier: self == .de ? "de_DE" : "en_US") }
}

/// Holds the chosen language and remembers it between launches. Changing it rebuilds the screen (the root keys its
/// content on `language`), so every text switches at once. The choice lives in the app group, so the widget, the
/// share sheet and the other extensions on the same phone show the same language as the app.
final class LanguageManager: ObservableObject {
    static let shared = LanguageManager()
    private static let key = "app_language"

    /// The app-group store, shared by the app and all its extensions on one phone. Falls back to the standard store
    /// if the group is not reachable (e.g. in a plain unit test), so the language still works.
    static let groupDefaults = UserDefaults(suiteName: SnapshotStore.appGroup) ?? .standard

    private let defaults: UserDefaults

    @Published var language: AppLanguage {
        didSet { defaults.set(language.rawValue, forKey: Self.key) }
    }

    init(defaults: UserDefaults = LanguageManager.groupDefaults) {
        self.defaults = defaults
        let stored = defaults.string(forKey: Self.key).flatMap(AppLanguage.init(rawValue:))
        language = stored ?? .de
    }
}

/// The right text for the chosen language. Write both at the call site, German first:
/// `Text(tr("Woche", "Week"))`. Every new user-facing text is bilingual from the start.
func tr(_ de: String, _ en: String) -> String {
    LanguageManager.shared.language == .de ? de : en
}
