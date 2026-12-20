import PhotosUI
import SwiftUI

/// "Rezept": photograph a recipe or choose a picture; the ingredients go onto a shopping list after asking for how
/// many people and for which list.
struct RecipePhotoButton: View {
    @StateObject private var model: RecipeViewModel
    @State private var choice: PhotosPickerItem?
    @State private var showPicker = false
    @State private var showCamera = false
    @State private var showSheet = false

    init(inbox: InboxViewModel) {
        _model = StateObject(wrappedValue: inbox.makeRecipeModel())
    }

    private var cameraAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var body: some View {
        VStack(spacing: 8) {
            Menu {
                if cameraAvailable {
                    Button { showCamera = true } label: { Label("Foto aufnehmen", systemImage: "camera") }
                        .accessibilityIdentifier("recipe-camera")
                }
                Button { showPicker = true } label: {
                    Label("Aus Fotos wählen", systemImage: "photo.on.rectangle")
                }
                .accessibilityIdentifier("recipe-library")
            } label: {
                Label(model.isReading ? "Ich lese das Rezept …" : "Rezept → Einkauf", systemImage: "fork.knife")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(Theme.surface, in: Capsule())
            }
            .disabled(model.isReading)
            .accessibilityIdentifier("recipe-suggest")
            if let text = model.message ?? model.confirmation {
                Text(text)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 12)
                    .background(Theme.sage, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .accessibilityIdentifier("recipe-message")
            }
        }
        .photosPicker(isPresented: $showPicker, selection: $choice, matching: .images)
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { image in read(PhotoPreparation.jpeg(from: image)) }
                .ignoresSafeArea()
        }
        .onChange(of: choice) { _, item in
            guard let item else { return }
            choice = nil
            Task { read(PhotoPreparation.jpeg(fromData: try? await item.loadTransferable(type: Data.self))) }
        }
        .sheet(isPresented: $showSheet) { RecipeSheet(model: model) }
    }

    private func read(_ jpeg: Data?) {
        Task {
            await model.read(photo: jpeg)
            await model.loadTargets()
            showSheet = model.recipe != nil
        }
    }
}

/// The recipe: for how many people, onto which list, and which ingredients.
struct RecipeSheet: View {
    @ObservedObject var model: RecipeViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper(
                        value: Binding(get: { model.people }, set: { model.setPeople($0) }),
                        in: Recipe.peopleRange
                    ) {
                        Text(model.people == 1 ? "Für 1 Person" : "Für \(model.people) Personen")
                    }
                    .accessibilityIdentifier("recipe-people")
                } header: {
                    Text(model.recipe?.title ?? "Rezept")
                } footer: {
                    if let servings = model.recipe?.servings {
                        Text("Das Rezept ist für \(servings) \(servings == 1 ? "Person" : "Personen") geschrieben.")
                    } else {
                        Text("Im Rezept steht keine Personenzahl. Die Mengen sind so übernommen, wie sie dort stehen.")
                    }
                }
                Section("Auf welche Liste?") {
                    Picker("Einkaufsliste", selection: $model.target) {
                        ForEach(model.shoppingLists) { Text($0.name).tag(RecipeTarget.list($0)) }
                        Text("Neue Einkaufsliste").tag(RecipeTarget.new)
                    }
                    .accessibilityIdentifier("recipe-list")
                    if model.target == .new {
                        TextField("Name der neuen Liste", text: $model.newListName)
                            .accessibilityIdentifier("recipe-new-name")
                    }
                }
                Section("Zutaten") {
                    ForEach(model.items) { item in
                        Button { model.toggle(item.id) } label: {
                            HStack {
                                Image(systemName: item.isSelected ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(item.isSelected ? Theme.accent : Theme.seed)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name).foregroundStyle(Theme.text)
                                    if let hint = item.hint {
                                        Text(hint).font(.system(size: 12)).foregroundStyle(Theme.muted)
                                    }
                                }
                                Spacer()
                                Text(item.quantity).foregroundStyle(Theme.muted)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("recipe-item-\(item.id)")
                    }
                }
            }
            .onChange(of: model.target) { _, _ in Task { await model.refreshExisting() } }
            .navigationTitle("Rezept")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Auf die Liste") {
                        Task { if await model.addToList() != nil { dismiss() } }
                    }
                    .disabled(!model.canAdd)
                    .accessibilityIdentifier("recipe-add")
                }
            }
        }
    }
}
