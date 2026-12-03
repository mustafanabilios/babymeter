import SwiftUI

extension Color {
    /// Adaptive color built from separate light/dark UIColor values.
    init(light: UIColor, dark: UIColor) {
        self = Color(UIColor { trait in
            trait.userInterfaceStyle == .dark ? dark : light
        })
    }

    /// Builds a color from a "RRGGBB" hex string, used by the baby theme gradients.
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: .alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let r = Double((value & 0xFF0000) >> 16) / 255
        let g = Double((value & 0x00FF00) >> 8) / 255
        let b = Double(value & 0x0000FF) / 255
        self = Color(red: r, green: g, blue: b)
    }
}

/// BabyMeter color palette — warm, joyful pastels with a confident coral accent.
enum BMColor {
    static let background = Color(
        light: UIColor(red: 1.00, green: 0.97, blue: 0.94, alpha: 1),
        dark: UIColor(red: 0.11, green: 0.09, blue: 0.14, alpha: 1)
    )
    static let cardBackground = Color(
        light: UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1),
        dark: UIColor(red: 0.16, green: 0.14, blue: 0.20, alpha: 1)
    )
    static let coral = Color(
        light: UIColor(red: 1.00, green: 0.51, blue: 0.42, alpha: 1),
        dark: UIColor(red: 1.00, green: 0.58, blue: 0.49, alpha: 1)
    )
    static let lavender = Color(
        light: UIColor(red: 0.60, green: 0.53, blue: 0.82, alpha: 1),
        dark: UIColor(red: 0.70, green: 0.63, blue: 0.90, alpha: 1)
    )
    static let sage = Color(
        light: UIColor(red: 0.51, green: 0.66, blue: 0.53, alpha: 1),
        dark: UIColor(red: 0.60, green: 0.75, blue: 0.62, alpha: 1)
    )
    static let sunshine = Color(
        light: UIColor(red: 0.98, green: 0.76, blue: 0.42, alpha: 1),
        dark: UIColor(red: 0.98, green: 0.80, blue: 0.50, alpha: 1)
    )
    static let textPrimary = Color(
        light: UIColor(red: 0.16, green: 0.12, blue: 0.14, alpha: 1),
        dark: UIColor(red: 0.96, green: 0.95, blue: 0.97, alpha: 1)
    )
    static let textSecondary = Color(
        light: UIColor(red: 0.45, green: 0.40, blue: 0.44, alpha: 1),
        dark: UIColor(red: 0.72, green: 0.69, blue: 0.76, alpha: 1)
    )
    static let flagAmber = Color(
        light: UIColor(red: 0.86, green: 0.55, blue: 0.15, alpha: 1),
        dark: UIColor(red: 0.95, green: 0.68, blue: 0.30, alpha: 1)
    )
    /// Deep olive-green used for the lifetime-unlock CTA — echoes `sage` but reads
    /// confidently as a "premium, trustworthy" tone against the warm paywall background.
    static let deepSage = Color(
        light: UIColor(red: 0.31, green: 0.40, blue: 0.31, alpha: 1),
        dark: UIColor(red: 0.52, green: 0.64, blue: 0.53, alpha: 1)
    )

    static var heroGradient: LinearGradient {
        LinearGradient(colors: [coral, lavender], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

extension Font {
    static func bmHeading(_ size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }

    static func bmBody(_ size: CGFloat = 16) -> Font {
        .system(size: size, weight: .regular, design: .default)
    }

    static func bmBodyMedium(_ size: CGFloat = 16) -> Font {
        .system(size: size, weight: .semibold, design: .default)
    }
}

enum BMRadius {
    static let card: CGFloat = 22
    static let control: CGFloat = 16
    static let pill: CGFloat = 100
}
