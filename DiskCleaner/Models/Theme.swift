import SwiftUI

enum Theme {
    static let background     = Color(hex: "0F1117")
    static let cardSurface    = Color(hex: "1C1E2A")
    static let cardBorder     = Color(hex: "2A2D3E")
    static let sizeAccent     = Color(hex: "F59E0B")
    static let actionBlue     = Color(hex: "3B82F6")
    static let actionBlueDark = Color(hex: "2563EB")
    static let secondaryText  = Color(hex: "6B7280")
    static let tertiaryText   = Color(hex: "9CA3AF")
    static let badgeBlue      = Color(hex: "60A5FA")
    static let badgeBlueBg    = Color(hex: "1A2744")
    static let ringTrack      = Color(hex: "1A1D2E")
    static let successGreen   = Color(hex: "22C55E")
    static let gradientTop    = Color(hex: "252840")
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255
        let g = Double((int >> 8) & 0xFF) / 255
        let b = Double(int & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}
