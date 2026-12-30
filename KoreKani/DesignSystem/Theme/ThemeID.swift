import SwiftUI

/// The five designs (R22.1). The raw value is what `AppSettings` stores (`settings.theme`).
enum ThemeID: String, CaseIterable, Sendable, Identifiable {
    case garten, hanji, nacht, pop, taegeuk

    /// The design of a learner who has not chosen one (R22.1).
    static let standard = ThemeID.garten

    var id: String { rawValue }

    /// "Garten", "Hanji", "Seoul bei Nacht", "Pop", "Taegeuk".
    var displayName: LocalizedStringResource {
        switch self {
        case .garten: LocalizedStringResource("common.theme.garten")
        case .hanji: LocalizedStringResource("common.theme.hanji")
        case .nacht: LocalizedStringResource("common.theme.nacht")
        case .pop: LocalizedStringResource("common.theme.pop")
        case .taegeuk: LocalizedStringResource("common.theme.taegeuk")
        }
    }

    var theme: AppTheme { AppTheme.theme(for: self) }
}
