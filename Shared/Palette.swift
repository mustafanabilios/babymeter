import SwiftUI
import UIKit

/// BabyMeter's palette: warm linen paper, soft ink, one confident clay accent and three
/// quiet supporting tones. Muted on purpose — tired eyes at 3 a.m. should feel rested here.
enum Palette {
    static let linen = Color(light: 0xF7F3EE, dark: 0x161412)
    static let surface = Color(light: 0xFFFFFF, dark: 0x211E1B)
    static let sunken = Color(light: 0xEFE8DF, dark: 0x2B2723)
    static let hairline = Color(light: 0xE7DFD5, dark: 0x37322D)

    static let ink = Color(light: 0x2A2420, dark: 0xF3EEE7)
    static let inkSoft = Color(light: 0x6E645C, dark: 0xB5AA9F)
    static let inkFaint = Color(light: 0xA2988E, dark: 0x7F756C)

    static let clay = Color(light: 0xC06B4E, dark: 0xE08A6C)
    static let claySoft = Color(light: 0xF5E3DA, dark: 0x3B2A23)
    static let sage = Color(light: 0x5F8063, dark: 0x9DBA9F)
    static let sageSoft = Color(light: 0xE4ECE1, dark: 0x24302A)
    static let sky = Color(light: 0x5F7FA0, dark: 0x9FB7D0)
    static let skySoft = Color(light: 0xE2E9F0, dark: 0x222B34)
    static let butter = Color(light: 0xB98A2C, dark: 0xE2BD6B)
    static let butterSoft = Color(light: 0xF6ECD6, dark: 0x332B1D)
    static let alert = Color(light: 0xB0473A, dark: 0xE8806F)
    static let alertSoft = Color(light: 0xF7E1DC, dark: 0x3D2421)
}

extension Color {
    init(light: UInt32, dark: UInt32) {
        self = Color(UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension Font {
    /// Editorial serif for names, ages and headlines. Arabic falls back to SF Arabic.
    static func serif(_ style: Font.TextStyle, weight: Font.Weight = .semibold) -> Font {
        .system(style, design: .serif, weight: weight)
    }

    static func serifSize(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
}
