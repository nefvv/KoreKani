import Testing
import UIKit
import KoreanCore
@testable import KoreKani

/// R22.3: text keeps 4.5:1 in every theme, light and dark, on every pair the screens use.
@MainActor
struct ThemeContrastTests {
    private typealias RGB = (r: Double, g: Double, b: Double)

    private func rgb(_ color: ThemeColor, _ style: UIUserInterfaceStyle) -> RGB {
        let resolved = color.uiColor.resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        resolved.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (Double(r), Double(g), Double(b))
    }

    private func luminance(_ c: RGB) -> Double {
        func linear(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }

    private func ratio(_ a: RGB, _ b: RGB) -> Double {
        let la = luminance(a), lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    private func ratio(_ a: ThemeColor, _ b: ThemeColor, _ style: UIUserInterfaceStyle) -> Double {
        ratio(rgb(a, style), rgb(b, style))
    }

    /// `color` at `alpha` over `base`, as drawn by `.background(color.opacity(alpha))`.
    private func blend(_ color: ThemeColor, over base: ThemeColor, alpha: Double, _ style: UIUserInterfaceStyle) -> RGB {
        let c = rgb(color, style), b = rgb(base, style)
        return (c.r * alpha + b.r * (1 - alpha), c.g * alpha + b.g * (1 - alpha), c.b * alpha + b.b * (1 - alpha))
    }

    @Test(arguments: ThemeID.allCases, [UIUserInterfaceStyle.light, .dark])
    func textContrast(id: ThemeID, style: UIUserInterfaceStyle) {
        let p = AppTheme.theme(for: id).palette
        let pairs: [(String, ThemeColor, ThemeColor)] = [
            ("text/background", p.text, p.background), ("text/surface", p.text, p.surface),
            ("secondaryText/background", p.secondaryText, p.background),
            ("secondaryText/surface", p.secondaryText, p.surface),
            // Tint colours text on the screen: back buttons, toolbar items, Form buttons, links.
            ("tint/background", p.tint, p.background), ("tint/surface", p.tint, p.surface),
            // Home due card.
            ("onAccent/accent", p.onAccent, p.accent),
            ("onHighlight/highlight", p.onHighlight, p.highlight),
            // Word class chip: secondary text on the background fill.
            ("chip secondaryText/background", p.secondaryText, p.background),
            // Hanji seal: background-coloured glyph on the error fill.
            ("seal background/error", p.background, p.error),
        ]
        for (name, fg, bg) in pairs {
            let value = ratio(fg, bg, style)
            #expect(value >= 4.5, "\(id) \(style.rawValue) \(name) = \(value)")
        }
    }

    @Test(arguments: [UIUserInterfaceStyle.light, .dark])
    func popColourBlockText(style: UIUserInterfaceStyle) {
        let p = AppTheme.pop.palette
        let value = ratio(p.onHighlight, p.success, style)
        #expect(value >= 4.5, "pop \(style.rawValue) onHighlight/success = \(value)")
    }

    /// Text standing directly on the drawn picture (R22.7). The shapes are opaque, so the worst case
    /// is the text on a plain area of each colour of the drawing.
    @Test(arguments: ThemeID.allCases, [UIUserInterfaceStyle.light, .dark])
    func textOnBackdrop(id: ThemeID, style: UIUserInterfaceStyle) {
        let theme = AppTheme.theme(for: id)
        let p = theme.palette
        for (index, ink) in (theme.backdrop?.inks ?? []).enumerated() {
            for (name, color) in [("text", p.text), ("secondaryText", p.secondaryText), ("tint", p.tint)] {
                let value = ratio(color, ink, style)
                #expect(value >= 4.5, "\(id) \(style.rawValue) \(name) on backdrop ink \(index) = \(value)")
            }
        }
    }

    /// Text drawn over a 15 % tint of the error, facet and stage colours (banner, badges, chips).
    @Test(arguments: ThemeID.allCases, [UIUserInterfaceStyle.light, .dark])
    func textOnTints(id: ThemeID, style: UIUserInterfaceStyle) {
        let p = AppTheme.theme(for: id).palette
        var tints: [(String, ThemeColor)] = [("error", p.error)]
        tints += p.facets.enumerated().map { ("facet\($0.offset)", $0.element) }
        tints += p.stages.enumerated().map { ("stage\($0.offset)", $0.element) }
        for (name, tint) in tints {
            for (baseName, base) in [("background", p.background), ("surface", p.surface)] {
                let fill = blend(tint, over: base, alpha: 0.15, style)
                let value = ratio(rgb(p.text, style), fill)
                #expect(value >= 4.5, "\(id) \(style.rawValue) text on \(name) tint over \(baseName) = \(value)")
            }
        }
    }

    @Test(arguments: ThemeID.allCases)
    func colourArraysMatchTheirEnums(id: ThemeID) {
        let p = AppTheme.theme(for: id).palette
        #expect(p.stages.count == StageGroup.allCases.count)
        #expect(p.facets.count == Facet.allCases.count)
    }

    @Test(arguments: ThemeID.allCases)
    func errorDiffersFromAccentAndSuccess(id: ThemeID) {
        let p = AppTheme.theme(for: id).palette
        #expect(p.error != p.accent)
        #expect(p.error != p.success)
        #expect(!p.facets.contains(p.error))
    }

    @Test func nachtIsTheSameInBothAppearances() {
        for (_, color) in AppTheme.nacht.palette.named { #expect(color.light == color.dark) }
    }
}
