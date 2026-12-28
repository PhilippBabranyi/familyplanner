import SwiftUI

/// One choice of a few, for one tap: "Heute", "Alle" or a person with the coloured letter.
struct ChoiceChip: View {
    let title: String
    /// The choice is a person and shows the letter.
    var isPerson = false
    let isOn: Bool
    let identifier: String
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            HStack(spacing: 8) {
                if isPerson { AssigneeBadge(assignee: title).accessibilityHidden(true) }
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(isOn ? Theme.surface : Theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.leading, isPerson ? 8 : 14)
            .padding(.trailing, 14)
            .frame(minHeight: 44)
            .background(isOn ? Theme.accent : Theme.surfaceAlt, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// Puts its pieces side by side and begins a new line when the width is used up.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let width = proposal.width ?? .infinity
        let frames = Self.frames(for: sizes, width: width, spacing: spacing)
        let used = frames.map(\.maxX).max() ?? 0
        return CGSize(width: width.isFinite ? width : used, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        for (subview, frame) in zip(subviews, Self.frames(for: sizes, width: bounds.width, spacing: spacing)) {
            let place = CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY)
            subview.place(at: place, proposal: ProposedViewSize(frame.size))
        }
    }

    /// Where every piece goes. A piece wider than the whole line gets a line of its own and is made narrower.
    static func frames(for sizes: [CGSize], width: CGFloat, spacing: CGFloat) -> [CGRect] {
        var frames: [CGRect] = []
        var origin = CGPoint.zero
        var lineHeight: CGFloat = 0
        for size in sizes {
            let pieceWidth = min(size.width, width)
            if origin.x > 0 && origin.x + pieceWidth > width {
                origin = CGPoint(x: 0, y: origin.y + lineHeight + spacing)
                lineHeight = 0
            }
            frames.append(CGRect(origin: origin, size: CGSize(width: pieceWidth, height: size.height)))
            origin.x += pieceWidth + spacing
            lineHeight = max(lineHeight, size.height)
        }
        return frames
    }
}
