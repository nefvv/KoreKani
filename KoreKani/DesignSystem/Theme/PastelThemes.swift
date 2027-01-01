import SwiftUI

// The first four pastel designs (R22.1, R22.7, design §21); the others are in PastelSeasonThemes.swift. Accents are light fills with dark labels; text,
// secondary text and tint also keep 4.5:1 on every colour of the backdrop (ThemeContrastTests).
extension AppTheme {
    /// "Kirschblüte": blossom pink with fresh green.
    static let bluete = AppTheme(
        id: .bluete,
        palette: ThemePalette(
            background: ThemeColor(0xFFF5F7, dark: 0x21151F),
            surface: ThemeColor(0xFFFDFD, dark: 0x2B2029),
            border: ThemeColor(0xF3D3DD, dark: 0x47333F),
            text: ThemeColor(0x3A2230, dark: 0xF9EAF0),
            secondaryText: ThemeColor(0x664756, dark: 0xD9BECA),
            accent: ThemeColor(0xF6A6BF, dark: 0xF3A5BE),
            tint: ThemeColor(0x96284F, dark: 0xF7AFC6),
            track: ThemeColor(0xFADFE7, dark: 0x47333F),
            onAccent: ThemeColor(0x431527, dark: 0x3A1122),
            highlight: ThemeColor(0xCFE6C6, dark: 0xB7D8AE),
            onHighlight: ThemeColor(0x23351F, dark: 0x1C2C18),
            success: ThemeColor(0x2F7D55, dark: 0x86D3A4),
            error: ThemeColor(0xB3311F, dark: 0xFF9A86),
            warning: ThemeColor(0x9A6A1E, dark: 0xE8BC72),
            stages: [
                ThemeColor(0xA896A0, dark: 0x9C8A95), ThemeColor(0x79B585, dark: 0x8FCB9A),
                ThemeColor(0x3F8F69, dark: 0x62B58C), ThemeColor(0x5B93BD, dark: 0x86B9DE),
                ThemeColor(0xDB5F8B, dark: 0xF58DB0), ThemeColor(0xB0823F, dark: 0xDDB070),
            ],
            facets: [ThemeColor(0x5B93BD, dark: 0x86B9DE), ThemeColor(0xC08A2E, dark: 0xE8BC72)]
        ),
        cardStyle: .pastel, buttonLook: .capsule, latinDesign: .rounded, forcesDark: false, backdrop: .bluete
    )

    /// "Seoul": lavender sky, mint hills, palace red.
    static let seoul = AppTheme(
        id: .seoul,
        palette: ThemePalette(
            background: ThemeColor(0xF4F4FC, dark: 0x15162A),
            surface: ThemeColor(0xFDFDFF, dark: 0x20223A),
            border: ThemeColor(0xDADCF0, dark: 0x363A5C),
            text: ThemeColor(0x262846, dark: 0xECEDFB),
            secondaryText: ThemeColor(0x4D5074, dark: 0xBEC1E3),
            accent: ThemeColor(0xB5B8F0, dark: 0xB3B6F2),
            tint: ThemeColor(0x4748A0, dark: 0xBFC2F8),
            track: ThemeColor(0xE3E4F5, dark: 0x363A5C),
            onAccent: ThemeColor(0x1F2150, dark: 0x191B40),
            highlight: ThemeColor(0xF8C3BA, dark: 0xF2B2A8),
            onHighlight: ThemeColor(0x4A1E18, dark: 0x3E1812),
            success: ThemeColor(0x2C7A5E, dark: 0x7FD3B0),
            error: ThemeColor(0xB5303A, dark: 0xFF969A),
            warning: ThemeColor(0x946518, dark: 0xE6BC74),
            stages: [
                ThemeColor(0x9698B5, dark: 0x8E91B2), ThemeColor(0x78B894, dark: 0x8CCBA6),
                ThemeColor(0x35896E, dark: 0x5AB797), ThemeColor(0x5C8FC8, dark: 0x88B6EA),
                ThemeColor(0xD8678A, dark: 0xF292B0), ThemeColor(0xAE8440, dark: 0xDCB272),
            ],
            facets: [ThemeColor(0x5C8FC8, dark: 0x88B6EA), ThemeColor(0xC58A35, dark: 0xE6BC74)]
        ),
        cardStyle: .pastel, buttonLook: .capsule, latinDesign: .rounded, forcesDark: false, backdrop: .seoul
    )

    /// "Jeju": tangerine and sea.
    static let jeju = AppTheme(
        id: .jeju,
        palette: ThemePalette(
            background: ThemeColor(0xF1FAF8, dark: 0x10201F),
            surface: ThemeColor(0xFCFFFE, dark: 0x1A2D2B),
            border: ThemeColor(0xCFE6DF, dark: 0x2F4946),
            text: ThemeColor(0x1C3A38, dark: 0xE6F5F1),
            secondaryText: ThemeColor(0x3F5D59, dark: 0xB4D2CC),
            accent: ThemeColor(0xFBB37C, dark: 0xF6AE78),
            tint: ThemeColor(0x0F615A, dark: 0x8FD6CB),
            track: ThemeColor(0xDDEFE9, dark: 0x2F4946),
            onAccent: ThemeColor(0x4A2206, dark: 0x3D1C05),
            highlight: ThemeColor(0xA9DFD6, dark: 0x93D0C6),
            onHighlight: ThemeColor(0x0F3732, dark: 0x0C2C28),
            success: ThemeColor(0x257A58, dark: 0x7CD3A8),
            error: ThemeColor(0xB8322A, dark: 0xFF9789),
            warning: ThemeColor(0x96650F, dark: 0xEBC06C),
            stages: [
                ThemeColor(0x8FA6A1, dark: 0x8AA29D), ThemeColor(0x74B87A, dark: 0x8CCB90),
                ThemeColor(0x2F8A62, dark: 0x57B78B), ThemeColor(0x3E93A8, dark: 0x74C0D2),
                ThemeColor(0xDB6A86, dark: 0xF291AA), ThemeColor(0xC27A2C, dark: 0xF0AE68),
            ],
            facets: [ThemeColor(0x3E93A8, dark: 0x74C0D2), ThemeColor(0xC58A2B, dark: 0xEBC06C)]
        ),
        cardStyle: .pastel, buttonLook: .capsule, latinDesign: .rounded, forcesDark: false, backdrop: .jeju
    )

    /// "Busan": sky blue with the yellow of the Gamcheon houses.
    static let busan = AppTheme(
        id: .busan,
        palette: ThemePalette(
            background: ThemeColor(0xF0F8FD, dark: 0x101C2A),
            surface: ThemeColor(0xFCFEFF, dark: 0x1A2938),
            border: ThemeColor(0xCDE2EF, dark: 0x30465A),
            text: ThemeColor(0x1D3448, dark: 0xE6F1FA),
            secondaryText: ThemeColor(0x415A6D, dark: 0xB4CCDE),
            accent: ThemeColor(0x96CCEE, dark: 0x90C7EC),
            tint: ThemeColor(0x1A5983, dark: 0x9AD0F3),
            track: ThemeColor(0xDCEBF5, dark: 0x30465A),
            onAccent: ThemeColor(0x0D2F47, dark: 0x0A2438),
            highlight: ThemeColor(0xFBDD8C, dark: 0xF3D27E),
            onHighlight: ThemeColor(0x43330A, dark: 0x362908),
            success: ThemeColor(0x267A5C, dark: 0x7CD2AC),
            error: ThemeColor(0xB93238, dark: 0xFF9A94),
            warning: ThemeColor(0x93650F, dark: 0xEBC16E),
            stages: [
                ThemeColor(0x8FA3B3, dark: 0x8A9FB0), ThemeColor(0x79B884, dark: 0x8FCB98),
                ThemeColor(0x2F8A6B, dark: 0x58B794), ThemeColor(0x3C86BF, dark: 0x74B3E6),
                ThemeColor(0xDC6C89, dark: 0xF393AB), ThemeColor(0xB98532, dark: 0xE6B768),
            ],
            facets: [ThemeColor(0x3C86BF, dark: 0x74B3E6), ThemeColor(0xC98A2B, dark: 0xEBC16E)]
        ),
        cardStyle: .pastel, buttonLook: .capsule, latinDesign: .rounded, forcesDark: false, backdrop: .busan
    )
}
