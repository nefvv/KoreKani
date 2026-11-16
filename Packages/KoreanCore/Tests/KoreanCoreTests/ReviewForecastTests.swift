import Testing
import Foundation
@testable import KoreanCore

@Suite struct ReviewForecastTests {
    private let now = TestSupport.referenceDate
    private let hour = TestSupport.hour

    private func item(_ id: String, stage: Int = 2, at date: Date?) -> ItemState {
        var state = TestSupport.state(id, stage: stage, nextReviewAt: date)
        state.nextReviewAt = date
        return state
    }

    @Test func emptyForecastHas24ZeroBuckets() {
        let forecast = ReviewForecast.next24h(items: [], now: now)
        #expect(forecast.dueNow == 0)
        #expect(forecast.buckets.count == 24)
        #expect(forecast.buckets.map(\.index) == Array(0..<24))
        #expect(forecast.buckets.allSatisfy { $0.count == 0 && $0.cumulative == 0 })
    }

    @Test func bucketsStartAtTheFullHour() {
        let now = self.now.addingTimeInterval(25 * 60 + 13)
        let forecast = ReviewForecast.next24h(items: [], now: now)
        #expect(forecast.buckets[0].start == self.now)
        #expect(forecast.buckets[5].start == self.now.addingTimeInterval(5 * hour))
        #expect(forecast.buckets[23].start == self.now.addingTimeInterval(23 * hour))
    }

    @Test func hourBoundary() {
        let boundary = now.addingTimeInterval(hour)
        let items = [
            item("a", at: boundary),
            item("b", at: boundary.addingTimeInterval(-1)),
        ]
        let forecast = ReviewForecast.next24h(items: items, now: now.addingTimeInterval(1800))
        #expect(forecast.buckets[0].count == 1)
        #expect(forecast.buckets[1].count == 1)
        #expect(forecast.buckets[0].cumulative == 1)
        #expect(forecast.buckets[1].cumulative == 2)
    }

    @Test func startOfBucketZeroIsIncluded() {
        let forecast = ReviewForecast.next24h(items: [item("a", at: now)], now: now.addingTimeInterval(600))
        #expect(forecast.buckets[0].count == 1)
    }

    @Test func overdueItemsAreInCumulativeOnly() {
        let items = [
            item("a", at: now.addingTimeInterval(-5 * hour)),
            item("b", at: now.addingTimeInterval(-1)),
            item("c", at: now.addingTimeInterval(2 * hour + 5)),
        ]
        let forecast = ReviewForecast.next24h(items: items, now: now.addingTimeInterval(10))
        #expect(forecast.buckets[0].count == 0)
        #expect(forecast.buckets[0].cumulative == 2)
        #expect(forecast.buckets[1].cumulative == 2)
        #expect(forecast.buckets[2].count == 1)
        #expect(forecast.buckets[2].cumulative == 3)
        #expect(forecast.buckets[23].cumulative == 3)
    }

    @Test func dueNowUsesIsDue() {
        let current = now.addingTimeInterval(1800)
        let items = [
            item("a", at: now.addingTimeInterval(-hour)),
            item("b", at: current),
            item("c", at: current.addingTimeInterval(1)),
            item("d", stage: 9, at: nil),
        ]
        #expect(ReviewForecast.next24h(items: items, now: current).dueNow == 2)
    }

    @Test func dueLaterInCurrentHourIsInBucketZeroButNotDueNow() {
        let forecast = ReviewForecast.next24h(items: [item("a", at: now.addingTimeInterval(3000))], now: now.addingTimeInterval(10))
        #expect(forecast.dueNow == 0)
        #expect(forecast.buckets[0].count == 1)
    }

    @Test(arguments: [0, 9])
    func stages0And9NeverCount(stage: Int) {
        let state = ItemState(itemID: "a", stage: stage, nextReviewAt: now.addingTimeInterval(hour))
        let forecast = ReviewForecast.next24h(items: [state], now: now)
        #expect(forecast.dueNow == 0)
        #expect(forecast.buckets.allSatisfy { $0.count == 0 && $0.cumulative == 0 })
        #expect(ReviewForecast.nextReviewDate(items: [state]) == nil)
    }

    @Test func itemWithoutDateNeverCounts() {
        let forecast = ReviewForecast.next24h(items: [item("a", at: nil)], now: now)
        #expect(forecast.dueNow == 0)
        #expect(forecast.buckets.allSatisfy { $0.cumulative == 0 })
    }

    @Test func itemBeyond24HoursIsInNoBucket() {
        let items = [
            item("a", at: now.addingTimeInterval(24 * hour - 1)),
            item("b", at: now.addingTimeInterval(24 * hour)),
            item("c", at: now.addingTimeInterval(100 * hour)),
        ]
        let forecast = ReviewForecast.next24h(items: items, now: now)
        #expect(forecast.buckets[23].count == 1)
        #expect(forecast.buckets[23].cumulative == 1)
        #expect(forecast.buckets.map(\.count).reduce(0, +) == 1)
    }

    @Test func manyItemsInOneBucket() {
        let items = (0..<5).map { item("i\($0)", at: now.addingTimeInterval(3 * hour + Double($0) * 600)) }
        let forecast = ReviewForecast.next24h(items: items, now: now)
        #expect(forecast.buckets[3].count == 5)
        #expect(forecast.buckets[2].cumulative == 0)
        #expect(forecast.buckets[3].cumulative == 5)
    }

    @Test func cumulativeNeverDecreases() {
        let items = (0..<10).map { item("i\($0)", at: now.addingTimeInterval(Double($0 * 7 - 5) * hour / 2)) }
        let cumulative = ReviewForecast.next24h(items: items, now: now).buckets.map(\.cumulative)
        #expect(cumulative == cumulative.sorted())
    }

    // MARK: nextReviewDate

    @Test func nextReviewDateIsEarliest() {
        let items = [
            item("a", at: now.addingTimeInterval(500 * hour)),
            item("b", at: now.addingTimeInterval(30 * hour)),
            item("c", at: now.addingTimeInterval(90 * hour)),
        ]
        #expect(ReviewForecast.nextReviewDate(items: items) == now.addingTimeInterval(30 * hour))
    }

    @Test func nextReviewDateOfNothingIsNil() {
        #expect(ReviewForecast.nextReviewDate(items: []) == nil)
        #expect(ReviewForecast.nextReviewDate(items: [item("a", at: nil)]) == nil)
    }

    /// T2.4: the forecast follows a `FixedClock` across the hour boundary.
    @Test func followsAFixedClockAcrossTheHourBoundary() {
        let clock = FixedClock(now.addingTimeInterval(59 * 60))
        let items = [
            item("a", at: now.addingTimeInterval(hour)),
            item("b", at: now.addingTimeInterval(2 * hour)),
        ]

        let before = ReviewForecast.next24h(items: items, now: clock.now())
        #expect(before.dueNow == 0)
        #expect(before.buckets[0].start == now)
        #expect(before.buckets.map(\.count).prefix(3) == [0, 1, 1])

        clock.advance(by: 60)
        let after = ReviewForecast.next24h(items: items, now: clock.now())
        #expect(after.dueNow == 1)
        #expect(after.buckets[0].start == now.addingTimeInterval(hour))
        #expect(after.buckets.map(\.count).prefix(2) == [1, 1])
        #expect(after.buckets[0].cumulative == 1)
        #expect(after.buckets[1].cumulative == 2)
    }
}
