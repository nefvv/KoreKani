import Foundation

/// The daily activity and the growth of the finished and harvested words (R24, design §17).
public struct ProgressHistory: Equatable, Sendable {
    /// One stored stage change.
    public struct LogEntry: Equatable, Sendable {
        public var date: Date
        public var fromStage: Int
        public var toStage: Int
        /// `true` for a review answer, nil for logs of V1, skips and relearns.
        public var isReview: Bool?

        public init(date: Date, fromStage: Int, toStage: Int, isReview: Bool?) {
            self.date = date
            self.fromStage = fromStage
            self.toStage = toStage
            self.isReview = isReview
        }

        /// A review answer. Without the flag (V1) both stages must be in review: skips go to 9
        /// and relearns start at 9.
        public var countsAsReview: Bool {
            isReview ?? ((1...8).contains(fromStage) && (1...8).contains(toStage))
        }
    }

    public struct Day: Equatable, Sendable, Identifiable {
        /// Start of the day.
        public let date: Date
        public let reviews: Int
        public let lessons: Int
        /// Words at stage 5 or higher at the end of the day.
        public let finished: Int
        /// Words at stage 9 at the end of the day.
        public let harvested: Int
        public var id: Date { date }

        public init(date: Date, reviews: Int, lessons: Int, finished: Int, harvested: Int) {
            self.date = date
            self.reviews = reviews
            self.lessons = lessons
            self.finished = finished
            self.harvested = harvested
        }
    }

    /// Every calendar day, ascending and without gaps, ending today.
    public let days: [Day]

    /// The last `count` days.
    public func last(_ count: Int) -> [Day] { Array(days.suffix(count)) }

    /// The series is anchored at the current counts and walked backwards, so words without a log
    /// cannot shift today's value. It starts at the first log or lesson and covers at least
    /// `minimumDays`. Entries after `today` (DEBUG time travel) are ignored.
    public static func build(
        logs: [LogEntry],
        lessonDates: [Date],
        finishedNow: Int,
        harvestedNow: Int,
        today: Date,
        calendar: Calendar,
        minimumDays: Int = 30
    ) -> ProgressHistory {
        struct Totals {
            var reviews = 0, lessons = 0, finished = 0, harvested = 0
        }
        func adding(_ count: Int, to day: Date) -> Date {
            calendar.startOfDay(for: calendar.date(byAdding: .day, value: count, to: day) ?? day)
        }
        let todayStart = calendar.startOfDay(for: today)
        var totals: [Date: Totals] = [:]
        for log in logs {
            let day = calendar.startOfDay(for: log.date)
            guard day <= todayStart else { continue }
            var total = totals[day] ?? Totals()
            if log.countsAsReview { total.reviews += 1 }
            total.finished += (log.toStage >= 5 ? 1 : 0) - (log.fromStage >= 5 ? 1 : 0)
            total.harvested += (log.toStage == 9 ? 1 : 0) - (log.fromStage == 9 ? 1 : 0)
            totals[day] = total
        }
        for date in lessonDates {
            let day = calendar.startOfDay(for: date)
            guard day <= todayStart else { continue }
            totals[day, default: Totals()].lessons += 1
        }

        let earliest = adding(1 - max(1, minimumDays), to: todayStart)
        let first = min(totals.keys.min() ?? earliest, earliest)
        var days: [Day] = []
        var finished = finishedNow
        var harvested = harvestedNow
        var day = todayStart
        while day >= first {
            let total = totals[day] ?? Totals()
            days.append(Day(
                date: day, reviews: total.reviews, lessons: total.lessons,
                finished: max(0, finished), harvested: max(0, harvested)
            ))
            finished -= total.finished
            harvested -= total.harvested
            day = adding(-1, to: day)
        }
        return ProgressHistory(days: days.reversed())
    }
}
