import SwiftUI
import UIKit

/// One colour token as a light/dark pair of 0xRRGGBB values. The dynamic `UIColor` and the SwiftUI
/// `Color` are built once, in the initialiser, and shared by every access.
struct ThemeColor: Sendable, Equatable {
    let light: UInt32
    let dark: UInt32
    let uiColor: UIColor
    let color: Color

    /// - Parameter dark: defaults to `light` (a colour that is the same in both appearances).
    init(_ light: UInt32, dark: UInt32? = nil) {
        let dark = dark ?? light
        self.light = light
        self.dark = dark
        let lightColor = ThemeColor.make(light), darkColor = ThemeColor.make(dark)
        let ui = UIColor { $0.userInterfaceStyle == .dark ? darkColor : lightColor }
        self.uiColor = ui
        self.color = Color(uiColor: ui)
    }

    static func == (lhs: ThemeColor, rhs: ThemeColor) -> Bool {
        lhs.light == rhs.light && lhs.dark == rhs.dark
    }

    private static func make(_ hex: UInt32) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

/// Every colour token of a theme (design §16). `stages` follows `StageGroup.allCases`, `facets`
/// follows `Facet.allCases`.
struct ThemePalette: Sendable, Equatable {
    var background: ThemeColor
    var surface: ThemeColor
    var border: ThemeColor
    var text: ThemeColor
    var secondaryText: ThemeColor
    var accent: ThemeColor
    /// Text-safe colour for tint (back buttons, toolbar items, Form buttons, links): 4.5:1 on
    /// `background` and `surface`. `accent` is for fills and may be too light for text.
    var tint: ThemeColor
    /// Track of progress bars (a light fill, not the border colour, which is ink in Pop).
    var track: ThemeColor
    var onAccent: ThemeColor
    var highlight: ThemeColor
    var onHighlight: ThemeColor
    var success: ThemeColor
    var error: ThemeColor
    var warning: ThemeColor
    var stages: [ThemeColor]
    var facets: [ThemeColor]

    /// Named tokens that carry text or a fill the text sits on, for tests and previews.
    var named: [(name: String, color: ThemeColor)] {
        [("background", background), ("surface", surface), ("border", border), ("text", text),
         ("secondaryText", secondaryText), ("accent", accent), ("tint", tint), ("track", track), ("onAccent", onAccent),
         ("highlight", highlight), ("onHighlight", onHighlight), ("success", success),
         ("error", error), ("warning", warning)]
    }
}
