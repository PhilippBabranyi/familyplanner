import SwiftUI

/// The name of a page: at the top left, on the level of the bell, which has its room on the right.
struct PageTitle<Accessory: View>: View {
    let text: String
    /// A button beside the bell, for what is needed rarely.
    @ViewBuilder let accessory: Accessory

    var body: some View {
        HStack(spacing: 8) {
            Text(text)
                .font(Theme.display(36))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            accessory
        }
        .frame(minHeight: 44)
        .padding(.trailing, PageFrame.bellRoom)
    }
}

extension PageTitle where Accessory == EmptyView {
    init(_ text: String) {
        self.init(text: text) { EmptyView() }
    }
}
