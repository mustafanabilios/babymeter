import SwiftUI
import UIKit

enum StoryAppearance {
    /// Navigation bar titles in the storybook face, in both languages.
    static func apply() {
        // The window itself is paper too, so no transition can ever flash bare white (or black).
        UIWindow.appearance().backgroundColor = UIColor(Palette.linen)
        guard let large = UIFont(name: "BalooBhaijaan2-Bold", size: 34),
              let inline = UIFont(name: "BalooBhaijaan2-SemiBold", size: 18) else { return }
        let ink = UIColor(Palette.ink)
        let bar = UINavigationBar.appearance()
        bar.largeTitleTextAttributes = [.font: UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: large), .foregroundColor: ink]
        bar.titleTextAttributes = [.font: UIFontMetrics(forTextStyle: .headline).scaledFont(for: inline), .foregroundColor: ink]
    }
}
