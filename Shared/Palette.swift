import SwiftUI
import UIKit

/// BabyMeter's "Hikaya" palette: an illustrated picture book. Warm paper, story-ink navy, soft
/// watercolour washes, one coral accent by day. At night the book turns into a bedtime story:
/// deep night-blue paper and warm lamplight accents with very little blue light.
enum Palette {
    static let linen = Color(light: 0xFBF6EE, dark: 0x151C36)
    static let surface = Color(light: 0xFFFFFF, dark: 0x222A4A)
    static let sunken = Color(light: 0xF4ECE1, dark: 0x2A3256)
    static let hairline = Color(light: 0xEDE3D6, dark: 0x343D64)

    static let ink = Color(light: 0x22304F, dark: 0xF4EEE6)
    static let inkSoft = Color(light: 0x5B6584, dark: 0xAEB4CF)
    static let inkFaint = Color(light: 0x8E95AD, dark: 0x7D84A6)

    /// Coral by day, lamplight amber at night.
    static let clay = Color(light: 0xB95536, dark: 0xFFC98A)
    static let claySoft = Color(light: 0xFCE6DB, dark: 0x3A3455)
    static let sage = Color(light: 0x447C59, dark: 0x8FCBA6)
    static let sageSoft = Color(light: 0xE2F0DF, dark: 0x233B42)
    static let sky = Color(light: 0x4A73A3, dark: 0x9DBCEB)
    static let skySoft = Color(light: 0xE1ECF8, dark: 0x263260)
    static let butter = Color(light: 0x93680E, dark: 0xF2CF7A)
    static let butterSoft = Color(light: 0xFCF0CF, dark: 0x3B3650)
    static let lilac = Color(light: 0x7560B5, dark: 0xC4B4F0)
    static let lilacSoft = Color(light: 0xEEE8FA, dark: 0x302B5A)
    static let alert = Color(light: 0xB8432F, dark: 0xFF8F7A)
    static let alertSoft = Color(light: 0xF9E1DB, dark: 0x45284A)

    /// Text and icons placed on an accent fill (clay, sage, ink…): light by day, night-blue at night,
    /// because every accent turns pale and luminous in the dark.
    static let onAccent = Color(light: 0xFFFFFF, dark: 0x151C36)

    // Watercolour washes painted behind screens and cards.
    static let washPeach = Color(light: 0xF6BFA3, dark: 0x3E3F7C)
    static let washSky = Color(light: 0xBBD5EE, dark: 0x2B3A72)
    static let washHoney = Color(light: 0xF5D88F, dark: 0x4B3E66)
    static let washLilac = Color(light: 0xD6CAEF, dark: 0x463A78)
    static let washMeadow = Color(light: 0xC3DFC0, dark: 0x24464A)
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
    /// Storybook display face for names, ages and headlines: Baloo Bhaijaan 2, rounded and warm,
    /// with full Arabic and Latin. Scales with Dynamic Type through `relativeTo`.
    static func serif(_ style: Font.TextStyle, weight: Font.Weight = .semibold) -> Font {
        .custom(StoryFont.name(for: weight), size: StoryFont.size(for: style), relativeTo: style)
    }

    static func serifSize(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .custom(StoryFont.name(for: weight), fixedSize: size)
    }
}

enum StoryFont {
    static func name(for weight: Font.Weight) -> String {
        switch weight {
        case .ultraLight, .thin, .light, .regular, .medium: return "BalooBhaijaan2-Medium"
        case .semibold: return "BalooBhaijaan2-SemiBold"
        case .bold: return "BalooBhaijaan2-Bold"
        default: return "BalooBhaijaan2-ExtraBold"
        }
    }

    static func size(for style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: return 34
        case .title: return 28
        case .title2: return 22
        case .title3: return 20
        case .headline, .body: return 17
        case .callout: return 16
        case .subheadline: return 15
        case .footnote: return 13
        case .caption: return 12
        case .caption2: return 11
        default: return 17
        }
    }
}
