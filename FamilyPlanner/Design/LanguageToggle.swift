import SwiftUI

/// Switches the app language between German and English. The chosen one is filled. Sits at the top.
struct LanguageToggle: View {
    @ObservedObject private var language = LanguageManager.shared

    var body: some View {
        HStack(spacing: 2) {
            ForEach(AppLanguage.allCases) { lang in
                let isOn = language.language == lang
                Button { language.language = lang } label: {
                    Text(lang.short)
                        .font(.app(.detail, .semibold))
                        .foregroundStyle(isOn ? Theme.surface : Theme.muted)
                        .frame(minWidth: 44, minHeight: 44)
                        .background(isOn ? Theme.accent : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(lang == .de ? tr("Deutsch", "German") : tr("Englisch", "English"))
                .accessibilityAddTraits(isOn ? .isSelected : [])
                .accessibilityIdentifier("language-\(lang.rawValue)")
            }
        }
        .padding(3)
        .background(Theme.surfaceAlt, in: Capsule())
    }
}
