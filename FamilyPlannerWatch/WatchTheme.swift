import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// The colours of the phone app (Theme.swift), the same values: cream background, light cards, dark green accent.
/// Headlines use the normal system font, no serif.
enum WatchTheme {
    static let background = Color(hex: 0xF4EFE6)
    static let card = Color(hex: 0xFBF8F2)
    static let cardEdge = Color(hex: 0xEBE4D6)
    static let text = Color(hex: 0x2F2E28)
    static let muted = Color(hex: 0x6B675A)
    static let accent = Color(hex: 0x4A6550)
    static let sage = Color(hex: 0xB3C3A3)
    static let sageLight = Color(hex: 0xE4EAD8)
    static let butter = Color(hex: 0xE5D8A9)
    /// A pickup nobody has taken over yet, like on the phone.
    static let pickupOpen = Color(hex: 0xC8473F)
    /// The red as text on the light background (darker, to be readable).
    static let pickupText = Color(hex: 0x9B2F28)
    static let pickupFill = Color(hex: 0xC8473F).opacity(0.14)

    /// The background of a screen: cream, with a dark green band at the very top. The time of the watch is drawn by the
    /// system in white there, and white on cream cannot be read.
    static let screen = LinearGradient(
        stops: [
            .init(color: accent, location: 0),
            .init(color: accent, location: 0.06),
            .init(color: background, location: 0.2),
            .init(color: background, location: 1)
        ],
        startPoint: .top, endPoint: .bottom
    )

    /// Headline font.
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold)
    }
}
