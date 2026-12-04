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

/// The colours of the phone app (Theme.swift), turned to a dark background because a watch face is dark: the cream
/// of the phone becomes the text colour, the sage green is the accent, cards are a lighter shade of the background.
enum WatchTheme {
    static let background = Color(hex: 0x1B211C)
    static let card = Color(hex: 0x2A322C)
    static let text = Color(hex: 0xF4EFE6)
    static let muted = Color(hex: 0xB5B09F)
    static let accent = Color(hex: 0xB3C3A3)
    static let sageLight = Color(hex: 0xE4EAD8)
    static let butter = Color(hex: 0xE5D8A9)
    /// A pickup nobody has taken over yet (a lighter red than on the phone, to read well on dark).
    static let pickupOpen = Color(hex: 0xE5675C)
    static let pickupFill = Color(hex: 0xC8473F).opacity(0.30)
    static let sageFill = Color(hex: 0xB3C3A3).opacity(0.22)

    /// Headline font, a serif like on the phone.
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold, design: .serif)
    }
}
