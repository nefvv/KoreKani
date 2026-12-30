import SwiftUI

/// The nine designs (R22.1), the pastel ones first. The raw value is what `AppSettings` stores (`settings.theme`).
enum ThemeID: String, CaseIterable, Sendable, Identifiable {
    case bluete, seoul, jeju, busan
    case garten, hanji, nacht, pop, taegeuk

    /// The design of a learner who has not chosen one (R22.1).
    static let standard = ThemeID.bluete

    var id: String { rawValue }

    /// "Kirschblüte", "Seoul", "Jeju", "Busan", "Garten", "Hanji", "Seoul bei Nacht", "Pop", "Taegeuk".
    var displayName: LocalizedStringResource {
        switch self {
        case .bluete: LocalizedStringResource("common.theme.bluete")
        case .seoul: LocalizedStringResource("common.theme.seoul")
        case .jeju: LocalizedStringResource("common.theme.jeju")
        case .busan: LocalizedStringResource("common.theme.busan")
        case .garten: LocalizedStringResource("common.theme.garten")
        case .hanji: LocalizedStringResource("common.theme.hanji")
        case .nacht: LocalizedStringResource("common.theme.nacht")
        case .pop: LocalizedStringResource("common.theme.pop")
        case .taegeuk: LocalizedStringResource("common.theme.taegeuk")
        }
    }

    var theme: AppTheme { AppTheme.theme(for: self) }
}
