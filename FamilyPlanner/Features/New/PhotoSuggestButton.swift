import PhotosUI
import SwiftUI

/// "Foto": take a picture of a document or choose one from the library; the AI makes suggestions out of it.
struct PhotoSuggestButton: View {
    @ObservedObject var inbox: InboxViewModel
    /// The photo gave something.
    let done: () -> Void
    @State private var choice: PhotosPickerItem?
    @State private var showPicker = false
    @State private var showCamera = false

    private var cameraAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var body: some View {
        Menu {
            if cameraAvailable {
                Button { showCamera = true } label: {
                    Label(tr("Foto aufnehmen", "Take photo"), systemImage: "camera")
                }
                    .accessibilityIdentifier("photo-camera")
            }
            Button { showPicker = true } label: {
                Label(tr("Aus Fotos wählen", "Choose from photos"), systemImage: "photo.on.rectangle")
            }
                .accessibilityIdentifier("photo-library")
        } label: {
            NewTile(title: tr("Foto", "Photo"), systemImage: "camera", isBusy: inbox.isReadingText)
        }
        .disabled(inbox.isReadingText)
        .accessibilityIdentifier("photo-suggest")
        .photosPicker(isPresented: $showPicker, selection: $choice, matching: .images)
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { image in
                read(PhotoPreparation.jpeg(from: image))
            }
            .ignoresSafeArea()
        }
        .onChange(of: choice) { _, item in
            guard let item else { return }
            choice = nil
            Task { read(PhotoPreparation.jpeg(fromData: try? await item.loadTransferable(type: Data.self))) }
        }
    }

    private func read(_ jpeg: Data?) {
        Task {
            await inbox.suggest(fromPhoto: jpeg)
            if inbox.pasteMessage == nil { done() }
        }
    }
}

/// The system camera. Calls `onPicture` with the photo, or not at all if the person cancels.
struct CameraPicker: UIViewControllerRepresentable {
    let onPicture: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let parent: CameraPicker

        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage { parent.onPicture(image) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
