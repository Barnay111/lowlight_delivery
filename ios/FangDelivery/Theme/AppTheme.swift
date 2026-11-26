import SwiftUI

// MARK: - App Color Palette (matches design screenshots)
enum AppColor {
    /// Vibrant primary brand orange (#FF5722 / #FF5A1F)
    static let primary = Color(hex: "#FF5A1F")
    /// Deep orange for gradients and pressed states
    static let primaryDark = Color(hex: "#E64A19")
    /// Soft orange tint for badges and highlights
    static let primaryLight = Color(hex: "#FFF2EC")
    /// Pure background light gray
    static let background = Color(hex: "#F8F9FA")
    /// Pure white for cards and sheets
    static let cardBackground = Color.white
    /// Dark primary text
    static let textPrimary = Color(hex: "#1A1A1A")
    /// Secondary muted gray text
    static let textSecondary = Color(hex: "#8E8E93")
    /// Subtle tertiary border/placeholder text
    static let textMuted = Color(hex: "#C7C7CC")
    /// Golden amber for star ratings
    static let ratingGold = Color(hex: "#FFA800")
    /// Fresh green for discounts and success
    static let discountGreen = Color(hex: "#10B981")
    /// Light gray divider
    static let divider = Color(hex: "#EEEEEE")
    /// Search field background
    static let searchBarBg = Color(hex: "#F2F3F5")
    
    // Gradients
    static let bannerGradient = LinearGradient(
        colors: [Color(hex: "#FF6600"), Color(hex: "#FF4500")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

// MARK: - App Fonts & Metrics
enum AppMetrics {
    static let cardRadius: CGFloat = 18
    static let buttonRadius: CGFloat = 26
    static let chipRadius: CGFloat = 18
    static let defaultPadding: CGFloat = 16
}

// MARK: - Hex Color Extension
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// MARK: - Card Shadow Modifier
struct CardShadowModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .shadow(color: Color.black.opacity(0.04), radius: 10, x: 0, y: 4)
    }
}

extension View {
    func cardShadow() -> some View {
        modifier(CardShadowModifier())
    }
}
