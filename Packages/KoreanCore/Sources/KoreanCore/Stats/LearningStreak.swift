import Foundation

/// The learning streak with its freezes (R23, design §17).
///
/// Nothing about freezes is stored: `evaluate` replays the days from the first active one, so the
/// same history always gives the same result.
public struct LearningStreak: Equatable, Sendable {
    public static let maxFreezes = 3
    /// Days until a used freeze comes back (R23.3).
    public static let refillDays = 7
    /// The number of days in `week`.
    public static let weekLength = 7

    public enum DayStatus: Equatable, Sendable {
        /// The learner studied.
        case active
        /// Missed, covered by a freeze.
        case frozen
        /// Missed without a freeze or without a running streak; also the days before the start.
        case missed
        /// Vacation (R23.4).
        case paused
        /// Today, not active yet: the day is not over.
        case open
    }

    public struct Day: Equatable, Sendable, Identifiable {
        /// Start of the day.
        public let date: Date
        public let status: DayStatus
        public var id: Date { date }
    }

    /// Active days in a row (freezes keep the streak but do not add to it).
    public let days: Int
    public let freezes: Int
    public let isActiveToday: Bool
    /// The day the next freeze comes back; nil while all are there.
    public let nextRefill: Date?
    /// Calendar days from today to `nextRefill`.
    public let daysUntilRefill: Int?
    /// The last 7 days, oldest first, ending today.
    public let week: [Day]

    /// - Parameters:
    ///   - activeDays: any instant within each active day; days after `today` are ignored.
    ///   - pausedDays: vacation periods; every day they touch is paused.
    ///
    /// When a refill and a missed day fall on the same day, the refill comes first, so the
    /// returned freeze can cover that day.
    public static func evaluate(
        activeDays: Set<Date>,
        pausedDays: [DateInterval],
        today: Date,
        calendar: Calendar
    ) -> LearningStreak {
        let todayStart = calendar.startOfDay(for: today)
        let active = Set(activeDays.map { calendar.startOfDay(for: $0) }.filter { $0 <= todayStart })
        let pauses = pausedDays.map { (calendar.startOfDay(for: $0.start), calendar.startOfDay(for: $0.end)) }
        func isPaused(_ day: Date) -> Bool { pauses.contains { $0.0 <= day && day <= $0.1 } }
        /// Calendar arithmetic, never 86,400 s: days are 23 or 25 hours long at DST changes.
        func adding(_ count: Int, to day: Date) -> Date {
            calendar.startOfDay(for: calendar.date(byAdding: .day, value: count, to: day) ?? day)
        }

        var streak = 0
        var freezes = maxFreezes
        var refill: Date?
        var statuses: [Date: DayStatus] = [:]
        var day = active.min() ?? adding(1, to: todayStart)
        while day <= todayStart {
            if let due = refill, day >= due {
                freezes += 1
                refill = freezes < maxFreezes ? adding(refillDays, to: due) : nil
            }
            if active.contains(day) {
                streak += 1
                statuses[day] = .active
            } else if isPaused(day) {
                statuses[day] = .paused
            } else if day == todayStart {
                statuses[day] = .open
            } else if streak > 0, freezes > 0 {
                freezes -= 1
                if refill == nil { refill = adding(refillDays, to: day) }
                statuses[day] = .frozen
            } else {
                streak = 0
                statuses[day] = .missed
            }
            day = adding(1, to: day)
        }

        let week = (0..<weekLength).reversed().map { offset -> Day in
            let date = adding(-offset, to: todayStart)
            let fallback: DayStatus = isPaused(date) ? .paused : date == todayStart ? .open : .missed
            return Day(date: date, status: statuses[date] ?? fallback)
        }
        return LearningStreak(
            days: streak,
            freezes: freezes,
            isActiveToday: active.contains(todayStart),
            nextRefill: refill,
            daysUntilRefill: refill.flatMap { calendar.dateComponents([.day], from: todayStart, to: $0).day },
            week: week
        )
    }
}
