import SwiftUI

/// Where the menu and the plus sit at the bottom of the screen. Both are drawn by different views (the menu by the
/// app, the plus by each page), so the measures live here, once.
enum BottomBar {
    /// Height of the menu and of the round plus.
    static let height: CGFloat = 62
    /// Distance to the left and right edge of the screen.
    static let margin: CGFloat = 16
    /// Space between the menu and the plus.
    static let gap: CGFloat = 8
    /// Distance to the lower safe area.
    static let bottom: CGFloat = 8
}

/// Rounded, floating navigation bar. Every page shows its icon and its name, all the same width, so that nothing moves
/// when another page is opened.
struct FloatingTabBar: View {
    /// The page that is open.
    let selection: Route
    /// Called for every tap, also on the page that is open already.
    let select: (Route) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Route.tabs) { button(for: $0) }
        }
        .padding(4)
        .frame(height: BottomBar.height)
        .background(Theme.surface, in: Capsule())
        .shadow(color: Theme.shadow, radius: 12, x: 0, y: 6)
    }

    /// A page under "Mehr" highlights "Mehr".
    static func isSelected(_ route: Route, selection: Route) -> Bool {
        route == selection.tab
    }

    private func button(for route: Route) -> some View {
        let isSelected = Self.isSelected(route, selection: selection)
        return Button {
            select(route)
        } label: {
            VStack(spacing: 3) {
                icon(of: route)
                    .frame(height: 24)
                    // The button is called by its visible name; the icon would add its own.
                    .accessibilityHidden(true)
                Text(route.title)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(isSelected ? Theme.accent : Theme.muted)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(isSelected ? Theme.sageLight : Color.clear, in: Capsule())
            // Without this only the drawn icon reacts; the three dots of "Mehr" are tiny and often missed.
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("tab-\(route.rawValue)")
    }

    @ViewBuilder
    private func icon(of route: Route) -> some View {
        if route == .start {
            DandelionIcon().frame(width: 24, height: 24)
        } else {
            Image(systemName: route.systemImage)
                .font(.system(size: 18, weight: .semibold))
        }
    }
}
