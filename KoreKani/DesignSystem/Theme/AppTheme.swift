import SwiftUI
import KoreanCore

/// One design: colour tokens, card and button look, Latin font design (design §16, R22.2).
/// One static value per `ThemeID`; read it from the environment (`@Environment(\.theme)`).
struct AppTheme: Sendable, Equatable {
    let id: ThemeID
    let palette: ThemePalette
    let cardStyle: CardStyle
    let buttonLook: ButtonLook
    /// Design of the Latin text (`.fontDesign`): Garten and Pop rounded, Hanji serif, others default.
    let latinDesign: Font.Design
    /// Only Seoul bei Nacht: dark in both appearances.
    let forcesDark: Bool
    /// The drawn picture behind the screens; only the pastel designs have one (R22.7).
    var backdrop: Backdrop?

    var background: Color { palette.background.color }
    var surface: Color { palette.surface.color }
    var border: Color { palette.border.color }
    var text: Color { palette.text.color }
    var secondaryText: Color { palette.secondaryText.color }
    var accent: Color { palette.accent.color }
    var tint: Color { palette.tint.color }
    var track: Color { palette.track.color }
    var onAccent: Color { palette.onAccent.color }
    var highlight: Color { palette.highlight.color }
    var onHighlight: Color { palette.onHighlight.color }
    var success: Color { palette.success.color }
    var error: Color { palette.error.color }
    var warning: Color { palette.warning.color }

    /// Fill of primary buttons: the accent, or the ink colour in Taegeuk.
    var primaryFill: Color { buttonLook.inkFilled ? text : accent }
    /// Label colour on `primaryFill`.
    var primaryLabel: Color { buttonLook.inkFilled ? background : onAccent }

    /// Icon and tint colour of a stage group.
    func stageColor(_ group: StageGroup) -> Color {
        palette.stages[StageGroup.allCases.firstIndex(of: group) ?? 0].color
    }

    /// Icon and tint colour of a question facet.
    func facetColor(_ facet: Facet) -> Color {
        palette.facets[Facet.allCases.firstIndex(of: facet) ?? 0].color
    }

    static func theme(for id: ThemeID) -> AppTheme {
        switch id {
        case .bluete: .bluete
        case .seoul: .seoul
        case .jeju: .jeju
        case .busan: .busan
        case .herbst: .herbst
        case .winter: .winter
        case .boseong: .boseong
        case .gyeongju: .gyeongju
        case .garten: .garten
        case .hanji: .hanji
        case .nacht: .nacht
        case .pop: .pop
        case .taegeuk: .taegeuk
        }
    }
}

// Light values come from docs/design-ideas/project/*.dc.html; dark values are chosen so that text,
// secondary text, onAccent and onHighlight keep 4.5:1 (R22.3, checked in ThemeContrastTests).
extension AppTheme {
    static let garten = AppTheme(
        id: .garten,
        palette: ThemePalette(
            background: ThemeColor(0xF4F1E6, dark: 0x121A15),
            surface: ThemeColor(0xFFFFFF, dark: 0x1C2820),
            border: ThemeColor(0xD5DDCF, dark: 0x2D3C32),
            text: ThemeColor(0x1F2A22, dark: 0xEAF1EA),
            secondaryText: ThemeColor(0x5D6B60, dark: 0xA3B3A7),
            accent: ThemeColor(0x23633F, dark: 0x6FCB8A),
            tint: ThemeColor(0x23633F, dark: 0x6FCB8A),
            track: ThemeColor(0xE3E8DA, dark: 0x2D3C32),
            onAccent: ThemeColor(0xFFFFFF, dark: 0x0E2A18),
            highlight: ThemeColor(0xF2C14E, dark: 0xF2C14E),
            onHighlight: ThemeColor(0x3D2C00, dark: 0x3D2C00),
            success: ThemeColor(0x2E8B57, dark: 0x5DB36A),
            error: ThemeColor(0xC0392B, dark: 0xFF8A80),
            warning: ThemeColor(0xB07A3B, dark: 0xE0A458),
            stages: [
                ThemeColor(0xA7B0A9, dark: 0x8E9A92), ThemeColor(0x5DB36A, dark: 0x7BD08A),
                ThemeColor(0x2E8B57, dark: 0x4FB07C), ThemeColor(0x3A8F94, dark: 0x5FB8BD),
                ThemeColor(0xD9668A, dark: 0xEE86A8), ThemeColor(0xB07A3B, dark: 0xCF9A5E),
            ],
            facets: [ThemeColor(0x2E8B57, dark: 0x4FB07C), ThemeColor(0xB8860B, dark: 0xE0B050)]
        ),
        cardStyle: .soft, buttonLook: .capsule, latinDesign: .rounded, forcesDark: false
    )

    static let hanji = AppTheme(
        id: .hanji,
        palette: ThemePalette(
            background: ThemeColor(0xF5EFE3, dark: 0x17140F),
            surface: ThemeColor(0xFBF8F1, dark: 0x211D17),
            border: ThemeColor(0xD9CDB6, dark: 0x3A332A),
            text: ThemeColor(0x1E1B18, dark: 0xEFE8DA),
            secondaryText: ThemeColor(0x685D4E, dark: 0xB5A992),
            accent: ThemeColor(0x2B2622, dark: 0xE8DFCB),
            tint: ThemeColor(0x2F6F62, dark: 0x6FB5A5),
            track: ThemeColor(0xE6DCC7, dark: 0x3A332A),
            onAccent: ThemeColor(0xF5EFE3, dark: 0x17140F),
            highlight: ThemeColor(0x2F6F62, dark: 0x6FB5A5),
            onHighlight: ThemeColor(0xFFFFFF, dark: 0x0F2A25),
            success: ThemeColor(0x2F7A3E, dark: 0x7CC48A),
            error: ThemeColor(0xB23A26, dark: 0xF08A78),
            warning: ThemeColor(0x9A7224, dark: 0xD9B36A),
            stages: [
                ThemeColor(0xA89F8C, dark: 0x8C8271), ThemeColor(0x7E9B5A, dark: 0x9DBB78),
                ThemeColor(0x2F6F62, dark: 0x6FB5A5), ThemeColor(0x3F7F9A, dark: 0x6FAAC4),
                ThemeColor(0xB23A26, dark: 0xF08A78), ThemeColor(0x9A7224, dark: 0xD9B36A),
            ],
            facets: [ThemeColor(0x2F6F62, dark: 0x6FB5A5), ThemeColor(0x9A7224, dark: 0xD9B36A)]
        ),
        cardStyle: .outlined, buttonLook: .hanji, latinDesign: .serif, forcesDark: false
    )

    /// "Seoul bei Nacht": the dark values in both appearances.
    static let nacht = AppTheme(
        id: .nacht,
        palette: ThemePalette(
            background: ThemeColor(0x0D0B1E),
            surface: ThemeColor(0x19163A),
            border: ThemeColor(0x2C2760),
            text: ThemeColor(0xF4F2FF),
            secondaryText: ThemeColor(0xA9A3D9),
            accent: ThemeColor(0xFF4FA3),
            tint: ThemeColor(0xFF4FA3),
            track: ThemeColor(0x2C2760),
            onAccent: ThemeColor(0x1A0716),
            highlight: ThemeColor(0xFFE45E),
            onHighlight: ThemeColor(0x2A2000),
            success: ThemeColor(0x5DF08E),
            error: ThemeColor(0xFF5C4D),
            warning: ThemeColor(0xFF9B4F),
            stages: [
                ThemeColor(0x8E88C6), ThemeColor(0x5DF08E), ThemeColor(0x34E0E8),
                ThemeColor(0x8EF1F5), ThemeColor(0xFF4FA3), ThemeColor(0xFFE45E),
            ],
            facets: [ThemeColor(0x34E0E8), ThemeColor(0xFF4FA3)]
        ),
        cardStyle: .glowing, buttonLook: .glow, latinDesign: .default, forcesDark: true
    )

    static let pop = AppTheme(
        id: .pop,
        palette: ThemePalette(
            background: ThemeColor(0xFFF8EC, dark: 0x17171B),
            surface: ThemeColor(0xFFFFFF, dark: 0x26262C),
            border: ThemeColor(0x1B1B1F, dark: 0xF4EFE6),
            text: ThemeColor(0x1B1B1F, dark: 0xF8F1E4),
            secondaryText: ThemeColor(0x5E5A52, dark: 0xB9B2A3),
            accent: ThemeColor(0xFF6B57, dark: 0xFF7F6D),
            tint: ThemeColor(0xB8371F, dark: 0xFF7F6D),
            track: ThemeColor(0xEFE4CF, dark: 0x3A3A42),
            onAccent: ThemeColor(0x1B1B1F, dark: 0x1B1B1F),
            highlight: ThemeColor(0xFFC93C, dark: 0xFFC93C),
            onHighlight: ThemeColor(0x1B1B1F, dark: 0x1B1B1F),
            success: ThemeColor(0x46D39A, dark: 0x46D39A),
            error: ThemeColor(0xC8102E, dark: 0xFF6B7D),
            warning: ThemeColor(0xE69500, dark: 0xFFB020),
            stages: [
                ThemeColor(0xD8D4CC, dark: 0x8A8680), ThemeColor(0x46D39A, dark: 0x46D39A),
                ThemeColor(0x2FA878, dark: 0x3FC08C), ThemeColor(0x5AB0FF, dark: 0x5AB0FF),
                ThemeColor(0xFF7FA8, dark: 0xFF7FA8), ThemeColor(0xFFC93C, dark: 0xFFC93C),
            ],
            facets: [ThemeColor(0x5AB0FF), ThemeColor(0xFFC93C)]
        ),
        cardStyle: .hard, buttonLook: .pop, latinDesign: .rounded, forcesDark: false
    )

    static let taegeuk = AppTheme(
        id: .taegeuk,
        palette: ThemePalette(
            background: ThemeColor(0xFFFFFF, dark: 0x0B0B0C),
            surface: ThemeColor(0xF6F6F6, dark: 0x1A1A1C),
            border: ThemeColor(0xE5E5E5, dark: 0x2E2E31),
            text: ThemeColor(0x111111, dark: 0xF2F2F2),
            secondaryText: ThemeColor(0x5E5E5E, dark: 0xB0B0B0),
            accent: ThemeColor(0x111111, dark: 0xF2F2F2),
            tint: ThemeColor(0x111111, dark: 0xF2F2F2),
            track: ThemeColor(0xE5E5E5, dark: 0x2E2E31),
            onAccent: ThemeColor(0xFFFFFF, dark: 0x0B0B0C),
            highlight: ThemeColor(0xCD2E3A, dark: 0xFF6B75),
            onHighlight: ThemeColor(0xFFFFFF, dark: 0x0B0B0C),
            success: ThemeColor(0x0047A0, dark: 0x6A9BE0),
            error: ThemeColor(0xCD2E3A, dark: 0xFF6B75),
            warning: ThemeColor(0xB26A00, dark: 0xE0A33A),
            stages: [
                ThemeColor(0xBDBDBD, dark: 0x8A8A8A), ThemeColor(0x7FA3D6, dark: 0x7FA3D6),
                ThemeColor(0x2E7D5B, dark: 0x4FB088), ThemeColor(0x0047A0, dark: 0x6A9BE0),
                ThemeColor(0xCD2E3A, dark: 0xFF6B75), ThemeColor(0x111111, dark: 0xF2F2F2),
            ],
            facets: [ThemeColor(0x0047A0, dark: 0x7FA3D6), ThemeColor(0x6B6B6B, dark: 0xA0A0A0)]
        ),
        cardStyle: .hairline, buttonLook: .ink, latinDesign: .default, forcesDark: false
    )
}
