import SwiftUI

/// The name of a page: at the top left, on the level of the bell, which has its room on the right.
struct PageTitle<Accessory: View>: View {
    let text: String
    /// A button beside the bell, for what is needed rarely.
    @ViewBuilder let accessory: Accessory

    var body: some View {
        HStack(spacing: 8) {
            Text(text)
                .font(.app(.title, .bold))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            accessory
        }
        .frame(minHeight: 44)
        .padding(.trailing, PageFrame.bellRoom)
        .padding(.bottom, Space.belowTitle)
    }
}

extension PageTitle where Accessory == EmptyView {
    init(_ text: String) {
        self.init(text: text) { EmptyView() }
    }
}

/// The top of a page that lies on top of another one: its name below the way back, and what belongs to it. The entries
/// begin at the same distance on every such page.
struct SubpageHead<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.app(.title, .bold))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .padding(.bottom, Space.belowTitle)
        .listCard(top: 8)
    }
}
