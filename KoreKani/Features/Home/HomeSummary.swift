import Foundation
import KoreanCore

/// Pure presentation logic of the Home screen, kept out of the views so it can be tested.
struct HomeSummary: Equatable {
    /// Progress to the unlock threshold, clamped to 0...1 (R2.3).
    let progressFraction: Double
    let knownCount: Int
    let threshold: Int
    /// Hours of the forecast that have reviews (the bars that get a cumulative label).
    let labeledBucketIndices: [Int]
    /// Reviews scheduled within the next 24 hours, overdue ones not counted.
    let scheduledIn24h: Int
    /// Everything due by the end of the forecast, overdue reviews included (the last cumulative
    /// value). Read by VoiceOver as the chart summary.
    let forecastTotal: Int

    init(progress: LevelProgressInfo?, forecast: ReviewForecast) {
        let threshold = progress?.threshold ?? 0
        let known = progress?.knownCount ?? 0
        self.knownCount = known
        self.threshold = threshold
        self.progressFraction = threshold > 0 ? min(1, max(0, Double(known) / Double(threshold))) : 0
        self.labeledBucketIndices = forecast.buckets.filter { $0.count > 0 }.map(\.index)
        self.scheduledIn24h = forecast.buckets.reduce(0) { $0 + $1.count }
        self.forecastTotal = forecast.buckets.last?.cumulative ?? 0
    }
}

extension HomeSummary {
    /// Items per stage number, 0...9 (every stage present), for the expandable Home stage rows.
    static func stageCounts(in states: [ItemState]) -> [Int: Int] {
        var counts = Dictionary(uniqueKeysWithValues: (0...9).map { ($0, 0) })
        for state in states { counts[min(max(state.stage, 0), 9), default: 0] += 1 }
        return counts
    }
}

/// Which day "Nächste Wiederholung …" names (R2.1). The next review can be days away (stage 5+),
/// so a bare time is only shown for today.
enum HomeNextReviewDay: Equatable {
    case today, tomorrow, later

    /// `now` is the model's time, never the system clock.
    init(next: Date, now: Date, calendar: Calendar = .current) {
        if calendar.isDate(next, inSameDayAs: now) {
            self = .today
        } else if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
                  calendar.isDate(next, inSameDayAs: tomorrow) {
            self = .tomorrow
        } else {
            self = .later
        }
    }
}

/// The single hint under the Home cards (R2.6, R2.7); only one is ever shown.
enum HomeHint: Equatable {
    /// R2.7: this many reviews are due (100 or more).
    case backlog(Int)
    /// R2.6: many items in the early stages.
    case overload
}

/// What the forecast card shows (R2.4, R2.8).
enum HomeForecastNote: Equatable {
    /// Reviews come due in the next 24 hours: the chart.
    case chart
    /// Reviews are due now, but none follow in the next 24 hours.
    case dueNowOnly(Int)
    /// Nothing is due and nothing is scheduled in the next 24 hours.
    case empty

    init(dueNow: Int, scheduledIn24h: Int) {
        if scheduledIn24h > 0 {
            self = .chart
        } else if dueNow > 0 {
            self = .dueNowOnly(dueNow)
        } else {
            self = .empty
        }
    }
}
