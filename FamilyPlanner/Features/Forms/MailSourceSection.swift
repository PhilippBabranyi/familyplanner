import SwiftUI

/// Shows which mail an entry was created from: sender, subject and a way to find the mail again.
struct MailSourceSection: View {
    let source: MailSource
    @Environment(\.openURL) private var openURL

    var body: some View {
        Section(tr("Aus einer Mail", "From an email")) {
            VStack(alignment: .leading, spacing: 4) {
                if !source.sender.isEmpty {
                    Text("\(tr("Von", "From")) \(source.sender)")
                        .font(.app(.detail))
                        .foregroundStyle(Theme.text)
                }
                if !source.subject.isEmpty {
                    Text("\(tr("Betreff", "Subject")): \(source.subject)")
                        .font(.app(.detail))
                        .foregroundStyle(Theme.muted)
                }
            }
            .accessibilityIdentifier("mail-source")
            if let link = source.link {
                Button {
                    // Gmail's app cannot open one single mail from a link, so the subject is copied
                    // for the search field there.
                    UIPasteboard.general.string = source.subject
                    openURL(link)
                } label: {
                    Label(tr("Betreff kopieren und Gmail öffnen", "Copy subject and open Gmail"),
                          systemImage: "envelope")
                }
                .accessibilityIdentifier("mail-source-open")
            }
        }
    }
}
