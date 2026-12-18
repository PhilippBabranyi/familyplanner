import PhotosUI
import SwiftUI

/// "Foto": take a picture of a document or choose one from the library; the AI makes suggestions out of it.
struct PhotoSuggestButton: View {
    @ObservedObject var inbox: InboxViewModel
    @State private var choice: PhotosPickerItem?
    @State private var showPicker = false
    @State private var showCamera = false

    private var cameraAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var body: some View {
        Menu {
            if cameraAvailable {
                Button { showCamera = true } label: { Label("Foto aufnehmen", systemImage: "camera") }
                    .accessibilityIdentifier("photo-camera")
            }
            Button { showPicker = true } label: { Label("Aus Fotos wählen", systemImage: "photo.on.rectangle") }
                .accessibilityIdentifier("photo-library")
        } label: {
            Label(inbox.isReadingText ? "Ich lese …" : "Foto", systemImage: "camera.viewfinder")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Theme.surface, in: Capsule())
        }
        .disabled(inbox.isReadingText)
        .accessibilityIdentifier("photo-suggest")
        .photosPicker(isPresented: $showPicker, selection: $choice, matching: .images)
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { image in
                Task { await inbox.suggest(fromPhoto: PhotoPreparation.jpeg(from: image)) }
            }
            .ignoresSafeArea()
        }
        .onChange(of: choice) { _, item in
            guard let item else { return }
            choice = nil
            Task {
                let data = try? await item.loadTransferable(type: Data.self)
                await inbox.suggest(fromPhoto: PhotoPreparation.jpeg(fromData: data))
            }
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
