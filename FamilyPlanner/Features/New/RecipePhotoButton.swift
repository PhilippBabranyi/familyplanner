import PhotosUI
import SwiftUI

/// "Rezept": photograph a recipe or choose a picture; the ingredients go onto a shopping list after asking for how
/// many people and for which list.
struct RecipePhotoButton: View {
    @ObservedObject var model: RecipeViewModel
    @State private var choice: PhotosPickerItem?
    @State private var showPicker = false
    @State private var showCamera = false
    @State private var showSheet = false

    private var cameraAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var body: some View {
        Menu {
            if cameraAvailable {
                Button { showCamera = true } label: {
                    Label(tr("Foto aufnehmen", "Take photo"), systemImage: "camera")
                }
                .accessibilityIdentifier("recipe-camera")
            }
            Button { showPicker = true } label: {
                Label(tr("Aus Fotos wählen", "Choose from photos"), systemImage: "photo.on.rectangle")
            }
            .accessibilityIdentifier("recipe-library")
        } label: {
            NewTile(title: tr("Rezept", "Recipe"), systemImage: "fork.knife", isBusy: model.isReading)
        }
        .disabled(model.isReading)
        .accessibilityIdentifier("recipe-suggest")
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
                        Text(model.people == 1 ? tr("Für 1 Person", "For 1 person")
                            : tr("Für \(model.people) Personen", "For \(model.people) people"))
                    }
                    .accessibilityIdentifier("recipe-people")
                } header: {
                    Text(model.recipe?.title ?? tr("Rezept", "Recipe"))
                } footer: {
                    if let servings = model.recipe?.servings {
                        Text(tr("Das Rezept ist für \(servings) \(servings == 1 ? "Person" : "Personen") "
                                  + "geschrieben.",
                                "The recipe is written for \(servings) \(servings == 1 ? "person" : "people")."))
                    } else {
                        Text(tr("Im Rezept steht keine Personenzahl. Die Mengen sind so übernommen, wie sie dort "
                                  + "stehen.",
                                "The recipe gives no number of people. The amounts are taken as they are."))
                    }
                }
                Section(tr("Auf welche Liste?", "Onto which list?")) {
                    Picker(tr("Einkaufsliste", "Shopping list"), selection: $model.target) {
                        ForEach(model.shoppingLists) { Text($0.name).tag(RecipeTarget.list($0)) }
                        Text(tr("Neue Einkaufsliste", "New shopping list")).tag(RecipeTarget.new)
                    }
                    .accessibilityIdentifier("recipe-list")
                    if model.target == .new {
                        TextField(tr("Name der neuen Liste", "Name of the new list"), text: $model.newListName)
                            .accessibilityIdentifier("recipe-new-name")
                    }
                }
                Section(tr("Zutaten", "Ingredients")) {
                    ForEach(model.items) { item in
                        Button { model.toggle(item.id) } label: {
                            HStack {
                                Image(systemName: item.isSelected ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(item.isSelected ? Theme.accent : Theme.seed)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name).foregroundStyle(Theme.text)
                                    if let hint = item.hint {
                                        Text(hint).font(.app(.small)).foregroundStyle(Theme.muted)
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
            .navigationTitle(tr("Rezept", "Recipe"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Abbrechen", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Auf die Liste", "Add to list")) {
                        Task { if await model.addToList() != nil { dismiss() } }
                    }
                    .disabled(!model.canAdd)
                    .accessibilityIdentifier("recipe-add")
                }
            }
        }
    }
}
