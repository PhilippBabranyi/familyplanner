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
/// content on `language`), so every text switches at once.
final class LanguageManager: ObservableObject {
    static let shared = LanguageManager()
    private static let key = "app_language"

    private let defaults: UserDefaults

    @Published var language: AppLanguage {
        didSet { defaults.set(language.rawValue, forKey: Self.key) }
    }

    init(defaults: UserDefaults = .standard) {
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
