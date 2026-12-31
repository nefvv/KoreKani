import SwiftUI

// Four more pastel designs (R22.1, R22.7), built like those in PastelThemes.swift and held to the same
// contrast rules (ThemeContrastTests).
extension AppTheme {
    /// "Herbst": maple red and gold of Seoraksan.
    static let herbst = AppTheme(
        id: .herbst,
        palette: ThemePalette(
            background: ThemeColor(0xFFF8F0, dark: 0x231813),
            surface: ThemeColor(0xFFFEFB, dark: 0x2F211B),
            border: ThemeColor(0xF0DCCB, dark: 0x4E3A30),
            text: ThemeColor(0x3B2418, dark: 0xFBEDE3),
            secondaryText: ThemeColor(0x67462F, dark: 0xE0C5B4),
            accent: ThemeColor(0xF5A98C, dark: 0xF2A587),
            tint: ThemeColor(0x8F2F12, dark: 0xFFB99E),
            track: ThemeColor(0xF7E3D6, dark: 0x4E3A30),
            onAccent: ThemeColor(0x46180A, dark: 0x3C1408),
            highlight: ThemeColor(0xFADF9B, dark: 0xF0D28A),
            onHighlight: ThemeColor(0x42320A, dark: 0x362808),
            success: ThemeColor(0x3E7845, dark: 0x9BD29B),
            error: ThemeColor(0xB02638, dark: 0xFF96A0),
            warning: ThemeColor(0x93630F, dark: 0xEBC06C),
            stages: [
                ThemeColor(0xAC9A8E, dark: 0xA6958A), ThemeColor(0x8DB373, dark: 0xA4CC8A),
                ThemeColor(0x4A8A58, dark: 0x79BA83), ThemeColor(0x5F8FB5, dark: 0x8FBBDC),
                ThemeColor(0xD9637A, dark: 0xF592A3), ThemeColor(0xC2792A, dark: 0xF0AF66),
            ],
            facets: [ThemeColor(0x5F8FB5, dark: 0x8FBBDC), ThemeColor(0xBE8426, dark: 0xEBC06C)]
        ),
        cardStyle: .pastel, buttonLook: .capsule, latinDesign: .rounded, forcesDark: false, backdrop: .herbst
    )

    /// "Winter": snow and camellia red.
    static let winter = AppTheme(
        id: .winter,
        palette: ThemePalette(
            background: ThemeColor(0xF5F9FC, dark: 0x141C29),
            surface: ThemeColor(0xFEFFFF, dark: 0x1F2A3A),
            border: ThemeColor(0xD6E2EC, dark: 0x36475C),
            text: ThemeColor(0x22303F, dark: 0xEBF2F9),
            secondaryText: ThemeColor(0x465768, dark: 0xBCCBDB),
            accent: ThemeColor(0xF2A3AE, dark: 0xEFA0AC),
            tint: ThemeColor(0x8E2742, dark: 0xF9B6C1),
            track: ThemeColor(0xE1EAF2, dark: 0x36475C),
            onAccent: ThemeColor(0x46101E, dark: 0x3C0D19),
            highlight: ThemeColor(0xBFDDF0, dark: 0xA9CFE8),
            onHighlight: ThemeColor(0x143347, dark: 0x0F2A3C),
            success: ThemeColor(0x26775F, dark: 0x7FD2B6),
            error: ThemeColor(0xB4301E, dark: 0xFF9C85),
            warning: ThemeColor(0x92640F, dark: 0xEAC070),
            stages: [
                ThemeColor(0x94A3B1, dark: 0x8E9EAE), ThemeColor(0x7BB594, dark: 0x90CBA9),
                ThemeColor(0x33876E, dark: 0x5DB89A), ThemeColor(0x4F8BC0, dark: 0x82B7E6),
                ThemeColor(0xD5607F, dark: 0xF390A9), ThemeColor(0xB28238, dark: 0xE0B46C),
            ],
            facets: [ThemeColor(0x4F8BC0, dark: 0x82B7E6), ThemeColor(0xC2862F, dark: 0xEAC070)]
        ),
        cardStyle: .pastel, buttonLook: .capsule, latinDesign: .rounded, forcesDark: false, backdrop: .winter
    )

    /// "Boseong": tea green.
    static let boseong = AppTheme(
        id: .boseong,
        palette: ThemePalette(
            background: ThemeColor(0xF7FBF1, dark: 0x141D15),
            surface: ThemeColor(0xFEFFFC, dark: 0x1F2B20),
            border: ThemeColor(0xD8E6C8, dark: 0x384B37),
            text: ThemeColor(0x24331C, dark: 0xEDF6E6),
            secondaryText: ThemeColor(0x46583A, dark: 0xC1D3B5),
            accent: ThemeColor(0xB4DA8E, dark: 0xAFD58A),
            tint: ThemeColor(0x35601A, dark: 0xBFE59B),
            track: ThemeColor(0xE4EFD8, dark: 0x384B37),
            onAccent: ThemeColor(0x1E350D, dark: 0x192D0A),
            highlight: ThemeColor(0xFBE2A0, dark: 0xF1D68F),
            onHighlight: ThemeColor(0x41330A, dark: 0x352908),
            success: ThemeColor(0x1F765A, dark: 0x7AD4B0),
            error: ThemeColor(0xB5322B, dark: 0xFF988A),
            warning: ThemeColor(0x92640E, dark: 0xEBC16C),
            stages: [
                ThemeColor(0x9AA68E, dark: 0x96A38B), ThemeColor(0x86B65E, dark: 0xA0CF78),
                ThemeColor(0x3E8A4F, dark: 0x6CBB7B), ThemeColor(0x4B90B0, dark: 0x7FC0DC),
                ThemeColor(0xD96A8B, dark: 0xF293AD), ThemeColor(0xB98430, dark: 0xE8B868),
            ],
            facets: [ThemeColor(0x4B90B0, dark: 0x7FC0DC), ThemeColor(0xC2882A, dark: 0xEBC16C)]
        ),
        cardStyle: .pastel, buttonLook: .capsule, latinDesign: .rounded, forcesDark: false, backdrop: .boseong
    )

    /// "Gyeongju": lilac evening and pink muhly grass.
    static let gyeongju = AppTheme(
        id: .gyeongju,
        palette: ThemePalette(
            background: ThemeColor(0xFAF6FD, dark: 0x1C1628),
            surface: ThemeColor(0xFFFEFF, dark: 0x282038),
            border: ThemeColor(0xE6DAF0, dark: 0x443858),
            text: ThemeColor(0x30223F, dark: 0xF3ECFA),
            secondaryText: ThemeColor(0x57466A, dark: 0xD0C0E2),
            accent: ThemeColor(0xD6B4EE, dark: 0xD2B0EC),
            tint: ThemeColor(0x6A2F96, dark: 0xDFC2F6),
            track: ThemeColor(0xEEE4F6, dark: 0x443858),
            onAccent: ThemeColor(0x341552, dark: 0x2C1147),
            highlight: ThemeColor(0xF8C6DC, dark: 0xF2B8D2),
            onHighlight: ThemeColor(0x4A1630, dark: 0x3F1128),
            success: ThemeColor(0x2A765A, dark: 0x82D3AF),
            error: ThemeColor(0xB42E33, dark: 0xFF9893),
            warning: ThemeColor(0x92620F, dark: 0xEABF72),
            stages: [
                ThemeColor(0xA49AB2, dark: 0x9D93AC), ThemeColor(0x7DB58D, dark: 0x93CBA2),
                ThemeColor(0x3A8768, dark: 0x62B693), ThemeColor(0x5C8CC6, dark: 0x8DB6EA),
                ThemeColor(0xD35F92, dark: 0xF28FB7), ThemeColor(0xAF823D, dark: 0xDEB26F),
            ],
            facets: [ThemeColor(0x5C8CC6, dark: 0x8DB6EA), ThemeColor(0xC08634, dark: 0xEABF72)]
        ),
        cardStyle: .pastel, buttonLook: .capsule, latinDesign: .rounded, forcesDark: false, backdrop: .gyeongju
    )
}
