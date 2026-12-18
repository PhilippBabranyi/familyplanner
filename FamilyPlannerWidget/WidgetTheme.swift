import SwiftUI

/// The colours of the phone app (Theme.swift), the same values as on the watch.
enum WidgetTheme {
    static let background = Color(hex: 0xF4EFE6)
    static let text = Color(hex: 0x2F2E28)
    static let muted = Color(hex: 0x6B675A)
    static let accent = Color(hex: 0x4A6550)
    static let pickupOpen = Color(hex: 0xC8473F)
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
