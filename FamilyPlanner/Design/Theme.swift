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

/// Muted, nature-inspired palette. Mirrors the design prototype.
enum Theme {
    static let background = Color(hex: 0xF4EFE6)
    static let surface = Color(hex: 0xFBF8F2)
    static let surfaceAlt = Color(hex: 0xEBE4D6)
    static let text = Color(hex: 0x2F2E28)
    static let muted = Color(hex: 0x6B675A)
    static let accent = Color(hex: 0x4A6550)
    static let sage = Color(hex: 0xB3C3A3)
    static let sageLight = Color(hex: 0xE4EAD8)
    /// Saturday and Sunday in the strip of days: cool and quiet next to the warm cream, and never louder than today.
    static let weekend = Color(hex: 0xE3E8EC)
    static let stem = Color(hex: 0x8FAE86)
    static let butter = Color(hex: 0xE5D8A9)
    static let peach = Color(hex: 0xD5AE9B)
    static let blue = Color(hex: 0xA9B9C2)
    static let lavender = Color(hex: 0xBDB6C7)
    static let seed = Color(hex: 0x8C8672)
    /// A pickup that nobody has taken over yet.
    static let pickupOpen = Color(hex: 0xC8473F)
    /// A pickup that was changed for one day, outside the weekly plan.
    static let pickupChanged = Color(hex: 0xE08A3C)
    /// The number at the bell: dark enough to be read in small, light digits.
    static let badge = Color(hex: 0xA8342C)
    /// Behind a question that waits for an answer ("Wer holt ab?" in `badge`).
    static let badgeLight = Color(hex: 0xF6E3DD)
    static let shadow = Color.black.opacity(0.12)

    /// Everything that is not a capsule or a circle has these round corners: cards, tiles, the days of the strip.
    static let cornerRadius: CGFloat = 24
    static let card = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
}
