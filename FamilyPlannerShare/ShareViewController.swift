import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// The "Familienplaner" entry in the share sheet. It takes a photo or a text from any app, leaves it in the shared
/// folder and says so. The app reads it when it is opened next. There is no login in the extension.
final class ShareViewController: UIViewController {
    private let box = ShareInbox.shared

    override func viewDidLoad() {
        super.viewDidLoad()
        let host = UIHostingController(rootView: ShareStatusView(state: .working))
        show(host)
        Task { @MainActor in
            let state = await store()
            host.rootView = ShareStatusView(state: state)
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            extensionContext?.completeRequest(returningItems: nil)
        }
    }

    private func show(_ host: UIViewController) {
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
    }

    /// Looks for a photo first, then for text. Stores the first thing it finds.
    private func store() async -> ShareStatusView.State {
        let providers = (extensionContext?.inputItems as? [NSExtensionItem])?.flatMap { $0.attachments ?? [] } ?? []
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
            if let data = await loadImageData(provider), let jpeg = PhotoPreparation.jpeg(fromData: data) {
                return box.add(photo: jpeg) ? .saved(photo: true) : .failed
            }
        }
        for provider in providers {
            if let text = await loadText(provider) {
                return box.add(text: text) ? .saved(photo: false) : .failed
            }
        }
        return .nothingUsable
    }

    private func loadImageData(_ provider: NSItemProvider) async -> Data? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.image.identifier, options: nil) { item, _ in
                switch item {
                case let url as URL: continuation.resume(returning: try? Data(contentsOf: url))
                case let data as Data: continuation.resume(returning: data)
                case let image as UIImage: continuation.resume(returning: image.pngData())
                default: continuation.resume(returning: nil)
                }
            }
        }
    }

    private func loadText(_ provider: NSItemProvider) async -> String? {
        for type in [UTType.plainText, UTType.url] where provider.hasItemConformingToTypeIdentifier(type.identifier) {
            let text: String? = await withCheckedContinuation { continuation in
                provider.loadItem(forTypeIdentifier: type.identifier, options: nil) { item, _ in
                    switch item {
                    case let text as String: continuation.resume(returning: text)
                    case let url as URL: continuation.resume(returning: url.absoluteString)
                    default: continuation.resume(returning: nil)
                    }
                }
            }
            if let text { return text }
        }
        return nil
    }
}

/// The small card that shows what happened.
struct ShareStatusView: View {
    enum State: Equatable {
        case working
        case saved(photo: Bool)
        case nothingUsable
        case failed
    }

    let state: State

    var body: some View {
        VStack(spacing: 12) {
            if state == .working {
                ProgressView()
            } else {
                Image(systemName: icon).font(.system(size: 40)).foregroundStyle(color)
            }
            Text(ShareStatusView.message(for: state))
                .font(.headline)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.regularMaterial)
    }

    static func message(for state: State) -> String {
        switch state {
        case .working: tr("Einen Moment …", "One moment …")
        case let .saved(photo):
            (photo ? tr("Foto", "Photo") : tr("Text", "Text"))
                + tr(" ist beim Familienplaner. Beim nächsten Öffnen der App kommen die Vorschläge in die Glocke.",
                     " is in Family Planner. The suggestions land in the bell next time you open the app.")
        case .nothingUsable:
            tr("Das kann der Familienplaner nicht lesen. Geteilt werden Fotos und Texte.",
               "Family Planner can't read that. You can share photos and texts.")
        case .failed:
            tr("Das hat nicht geklappt. Bitte noch einmal versuchen.",
               "That didn't work. Please try again.")
        }
    }

    private var icon: String {
        switch state {
        case .saved: "checkmark.circle.fill"
        default: "exclamationmark.triangle.fill"
        }
    }

    private var color: Color {
        if case .saved = state { return .green }
        return .orange
    }
}
