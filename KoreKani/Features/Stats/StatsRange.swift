import Foundation

/// The time ranges of "Fortschritt" (R24.2).
enum StatsRange: CaseIterable, Identifiable, Sendable {
    case month, quarter, all

    /// The days of the activity chart.
    static let activityDays = 30

    var id: Self { self }

    /// nil: everything.
    var dayCount: Int? {
        switch self {
        case .month: 30
        case .quarter: 90
        case .all: nil
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .month: LocalizedStringResource("stats.growth.range.month", table: "Stats")
        case .quarter: LocalizedStringResource("stats.growth.range.quarter", table: "Stats")
        case .all: LocalizedStringResource("stats.growth.range.all", table: "Stats")
        }
    }
}
