import Foundation

/// The reviews of the next 24 hours, grouped by hour (R2.4, design §3 Forecast).
public struct ReviewForecast: Sendable, Equatable {
    public struct Bucket: Sendable, Equatable, Identifiable {
        /// 0…23.
        public let index: Int
        /// `floorToHour(now) + index h`.
        public let start: Date
        /// Items in review (stages 1–8) with `nextReviewAt` in `[start, start + 1 h)`.
        public let count: Int
        /// Items in review with `nextReviewAt < start + 1 h`: everything that is due by the end
        /// of this hour if no review is done until then. Includes reviews that were already
        /// overdue before bucket 0.
        public let cumulative: Int

        public var id: Int { index }

        public init(index: Int, start: Date, count: Int, cumulative: Int) {
            self.index = index
            self.start = start
            self.count = count
            self.cumulative = cumulative
        }
    }

    /// Items due right now (R5.1).
    public let dueNow: Int
    /// Always 24 buckets.
    public let buckets: [Bucket]

    public init(dueNow: Int, buckets: [Bucket]) {
        self.dueNow = dueNow
        self.buckets = buckets
    }

    /// Bucket *i* counts items with `nextReviewAt` in
    /// `[floorToHour(now) + i h, floorToHour(now) + (i + 1) h)`. Only stages 1–8 count.
    public static func next24h(items: [ItemState], now: Date) -> ReviewForecast {
        let hour: TimeInterval = 3600
        let firstStart = SRSEngine.floorToHour(now)
        let scheduled = items.filter(\.isInReview).compactMap(\.nextReviewAt)
        var counts = [Int](repeating: 0, count: 24)
        var overdue = 0
        for date in scheduled {
            let offset = date.timeIntervalSince(firstStart)
            if offset < 0 {
                overdue += 1
            } else if offset < 24 * hour {
                counts[Int(offset / hour)] += 1
            }
        }
        var cumulative = overdue
        let buckets = (0..<24).map { index -> Bucket in
            cumulative += counts[index]
            return Bucket(
                index: index,
                start: firstStart.addingTimeInterval(Double(index) * hour),
                count: counts[index],
                cumulative: cumulative
            )
        }
        return ReviewForecast(dueNow: items.filter { $0.isDue(at: now) }.count, buckets: buckets)
    }

    /// The earliest `nextReviewAt` of all items in review, also when it is more than 24 h away.
    /// `nil` when nothing is scheduled. Used for "Nächste Wiederholung um …" (R2.1).
    public static func nextReviewDate(items: [ItemState]) -> Date? {
        items.filter(\.isInReview).compactMap(\.nextReviewAt).min()
    }
}
