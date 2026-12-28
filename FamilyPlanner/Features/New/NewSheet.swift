import SwiftUI

/// What the plus can make. The same everywhere in the app.
enum NewChoice: String, CaseIterable, Identifiable {
    case appointment, task, list, absence, occasion

    var id: String { rawValue }

    var title: String {
        switch self {
        case .appointment: return "Termin"
        case .task: return "Aufgabe"
        case .list: return "Einkauf oder Liste"
        case .absence: return "Urlaub oder Abwesenheit"
        case .occasion: return "Geburtstag oder Anlass"
        }
    }

    var detail: String {
        switch self {
        case .appointment: return "mit Uhrzeit, für einen oder alle"
        case .task: return "etwas, das jemand erledigt"
        case .list: return "mehrere Einträge am Stück"
        case .absence: return "mit Packliste, wenn du willst"
        case .occasion: return "kommt jedes Jahr wieder"
        }
    }

    var systemImage: String {
        switch self {
        case .appointment: return "calendar"
        case .task: return "checkmark.square"
        case .list: return "cart"
        case .absence: return "airplane"
        case .occasion: return "gift"
        }
    }
}

/// What the plus shows: the things one can make, and below what the app can read out of a picture or a text.
struct NewSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var inbox: InboxViewModel
    @StateObject private var recipe: RecipeViewModel
    let choose: (NewChoice) -> Void
    /// The picture or the text gave suggestions: they wait at the bell.
    let showSuggestions: () -> Void

    init(inbox: InboxViewModel, choose: @escaping (NewChoice) -> Void, showSuggestions: @escaping () -> Void) {
        self.inbox = inbox
        self.choose = choose
        self.showSuggestions = showSuggestions
        _recipe = StateObject(wrappedValue: inbox.makeRecipeModel())
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(NewChoice.allCases) { choice in row(choice) }
                }
                // The system greys the rows of a sheet that is not at full height.
                .listRowBackground(Theme.surface)
                Section("Aus einem Bild oder Text übernehmen") {
                    HStack(spacing: 8) {
                        PhotoSuggestButton(inbox: inbox, done: showSuggestions)
                        PasteTextButton(inbox: inbox, done: showSuggestions)
                        RecipePhotoButton(model: recipe)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    if let message = recipe.message ?? recipe.confirmation ?? inbox.pasteMessage {
                        Text(message)
                            .font(.system(size: 15))
                            .foregroundStyle(Theme.text)
                            .accessibilityIdentifier("new-message")
                    }
                }
            }
            .softFormStyle()
            .contentMargins(.top, 8, for: .scrollContent)
            .navigationTitle("Neu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
            }
        }
        .presentationDetents([.fraction(0.8), .large])
        .onAppear { inbox.clearMessage() }
        .onDisappear { inbox.clearMessage() }
    }

    private func row(_ choice: NewChoice) -> some View {
        Button { choose(choice) } label: {
            HStack(spacing: 12) {
                Image(systemName: choice.systemImage)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 40, height: 40)
                    .background(Theme.sageLight, in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text(choice.title)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.text)
                    Text(choice.detail)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.seed)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(choice.title)
        .accessibilityHint(choice.detail)
        .accessibilityIdentifier("new-\(choice.rawValue)")
    }
}

/// The look of the three buttons that read something.
struct NewTile: View {
    let title: String
    let systemImage: String
    /// The app is reading just now.
    var isBusy = false

    var body: some View {
        VStack(spacing: 8) {
            if isBusy {
                ProgressView().tint(Theme.accent).frame(height: 24)
            } else {
                Image(systemName: systemImage)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(height: 24)
            }
            Text(isBusy ? "Ich lese …" : title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, minHeight: 84)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .contentShape(Rectangle())
    }
}
