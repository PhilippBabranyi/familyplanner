import SwiftUI

/// "Die täglichen Hinweise laufen nicht mehr …": a tap opens the diagnosis page.
struct DigestBanner: View {
    @ObservedObject var watch: DigestWatch
    let open: () -> Void

    var body: some View {
        if let message = watch.message {
            Button(action: open) {
                Text(message)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Theme.butter, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("digest-banner")
        }
    }
}
