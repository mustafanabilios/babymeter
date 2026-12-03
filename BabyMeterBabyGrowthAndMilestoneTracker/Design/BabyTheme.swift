import SwiftUI

/// A joyful, 5-stop gradient identity a parent can pick for their baby — used for the
/// avatar, profile switcher rings, a few Dashboard accents, and the app's tint while
/// that baby's profile is active. Every palette is hand-tuned to stay warm and readable
/// in both light and dark mode.
struct BabyTheme: Identifiable, Hashable {
    let id: String
    let name: String
    private let hexStops: [String]

    var colors: [Color] { hexStops.map { Color(hex: $0) } }

    /// The most saturated stop — used for buttons, icons, rings, and app tint.
    var accentColor: Color { colors.first ?? BMColor.coral }

    var gradient: LinearGradient {
        LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static let all: [BabyTheme] = [
        BabyTheme(id: "coralSunrise", name: "Coral Sunrise", hexStops: ["FF7E67", "FF9F76", "FFC178", "FFD98A", "FFF0B3"]),
        BabyTheme(id: "lavenderDream", name: "Lavender Dream", hexStops: ["8E7CC3", "A78BFA", "C4A8F0", "E0C3FC", "F3D9FA"]),
        BabyTheme(id: "sageMeadow", name: "Sage Meadow", hexStops: ["3F8F5C", "6BAF7C", "9BD3A0", "C8E8B8", "EEF6D2"]),
        BabyTheme(id: "skyBloom", name: "Sky Bloom", hexStops: ["3F9BD1", "64BEDD", "94D9E6", "C3EFE5", "EAF9E2"]),
        BabyTheme(id: "berryBliss", name: "Berry Bliss", hexStops: ["C2185B", "DE5C93", "EE8FB6", "F6B8CF", "FCE1EC"]),
        BabyTheme(id: "buttercup", name: "Buttercup", hexStops: ["F0B429", "F6CB5B", "FAD98A", "FCE7B4", "FFF6DA"]),
        BabyTheme(id: "oceanMint", name: "Ocean Mint", hexStops: ["1B998B", "3FBBA4", "70D9C4", "A2E9D9", "D4F6EE"]),
        BabyTheme(id: "peachBlossom", name: "Peach Blossom", hexStops: ["FF6F91", "FF93A8", "FFB6BF", "FFD6D3", "FFEFE9"]),
    ]

    static let `default` = all[0]

    static func theme(for id: String?) -> BabyTheme {
        guard let id, let match = all.first(where: { $0.id == id }) else { return .default }
        return match
    }
}
