import SwiftUI

/// What the plus can make. The same everywhere in the app.
enum NewChoice: String, CaseIterable, Identifiable {
    case appointment, task, list, absence, occasion

    var id: String { rawValue }

    var title: String {
        switch self {
        case .appointment: return tr("Termin", "Appointment")
        case .task: return tr("Aufgabe", "Task")
        case .list: return tr("Einkauf oder Liste", "Shopping or list")
        case .absence: return tr("Urlaub oder Abwesenheit", "Trip or time away")
        case .occasion: return tr("Geburtstag oder Anlass", "Birthday or occasion")
        }
    }

    var detail: String {
        switch self {
        case .appointment: return tr("mit Uhrzeit, für einen oder alle", "with a time, for one or all")
        case .task: return tr("etwas, das jemand erledigt", "something someone does")
        case .list: return tr("mehrere Einträge am Stück", "several entries at once")
        case .absence: return tr("mit Packliste, wenn du willst", "with a packing list if you like")
        case .occasion: return tr("kommt jedes Jahr wieder", "comes back every year")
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
                Section(tr("Aus einem Bild oder Text übernehmen", "Take from a picture or text")) {
                    HStack(spacing: 8) {
                        PhotoSuggestButton(inbox: inbox, done: showSuggestions)
                        PasteTextButton(inbox: inbox, done: showSuggestions)
                        RecipePhotoButton(model: recipe)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    if let message = recipe.message ?? recipe.confirmation ?? inbox.pasteMessage {
                        Text(message)
                            .font(.app(.detail))
                            .foregroundStyle(Theme.text)
                            .accessibilityIdentifier("new-message")
                    }
                }
            }
            .softFormStyle()
            .contentMargins(.top, 8, for: .scrollContent)
            .navigationTitle(tr("Neu", "New"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("Abbrechen", "Cancel")) { dismiss() }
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
                    .font(.app(.body, .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 40, height: 40)
                    .background(Theme.sageLight, in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text(choice.title)
                        .font(.app(.body, .semibold))
                        .foregroundStyle(Theme.text)
                    Text(choice.detail)
                        .font(.app(.small))
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.app(.small, .semibold))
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
                    .font(.app(.heading, .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(height: 24)
            }
            Text(isBusy ? tr("Ich lese …", "Reading …") : title)
                .font(.app(.detail, .semibold))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, minHeight: 84)
        .background(Theme.surface, in: Theme.card)
        .contentShape(Rectangle())
    }
}
