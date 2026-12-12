import SwiftUI

/// Same palette as the customer app, so both products look like one brand.
enum PColor {
    static let primary = Color(hex: "#FF5A1F")
    static let primaryLight = Color(hex: "#FFF2EC")
    static let background = Color(hex: "#F8F9FA")
    static let card = Color.white
    static let text = Color(hex: "#1A1A1A")
    static let textSecondary = Color(hex: "#8E8E93")
    static let divider = Color(hex: "#EEEEEE")
    static let green = Color(hex: "#10B981")
    static let blue = Color(hex: "#3B82F6")
    static let amber = Color(hex: "#F59E0B")
    static let red = Color(hex: "#EF4444")
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255
        let g = Double((int >> 8) & 0xFF) / 255
        let b = Double(int & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1)
    }
}

enum Money {
    private static let formatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = " "
        f.maximumFractionDigits = 0
        return f
    }()

    static func tenge(_ value: Double) -> String {
        (formatter.string(from: NSNumber(value: value)) ?? "\(Int(value))") + " ₸"
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = PColor.primary
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(color.opacity(configuration.isPressed ? 0.8 : 1))
            .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    var color: Color = PColor.text
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(color)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color(hex: "#F2F3F5").opacity(configuration.isPressed ? 0.6 : 1))
            .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

/// Russian plural: plural(1, "доставка", "доставки", "доставок") → "1 доставка".
func plural(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
    let mod10 = n % 10, mod100 = n % 100
    let word = mod10 == 1 && mod100 != 11 ? one : (2...4).contains(mod10) && !(12...14).contains(mod100) ? few : many
    return "\(n) \(word)"
}
