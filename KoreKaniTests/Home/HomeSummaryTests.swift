import Testing
import Foundation
import KoreanCore
@testable import KoreKani

@Suite("HomeSummaryTests")
@MainActor
struct HomeSummaryTests {
    private static var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    @Test func fractionIsClamped() {
        let forecast = ReviewForecast.next24h(items: [], now: Fixture.date)
        let over = HomeSummary(progress: LevelProgressInfo(level: 1, knownCount: 12, threshold: 9, itemCount: 10), forecast: forecast)
        #expect(over.progressFraction == 1)
        let half = HomeSummary(progress: LevelProgressInfo(level: 1, knownCount: 3, threshold: 6, itemCount: 7), forecast: forecast)
        #expect(half.progressFraction == 0.5)
        #expect(HomeSummary(progress: nil, forecast: forecast).progressFraction == 0)
    }

    @Test func labelsOnlyBucketsWithReviews() {
        let hour = SRSEngine.floorToHour(Fixture.date)
        let state = ItemState(itemID: "a", stage: 2, startedAt: hour, nextReviewAt: hour.addingTimeInterval(3 * 3600 + 60))
        let forecast = ReviewForecast.next24h(items: [state], now: Fixture.date)
        let summary = HomeSummary(progress: nil, forecast: forecast)
        #expect(summary.labeledBucketIndices == [3])
        #expect(summary.scheduledIn24h == 1)
        #expect(summary.forecastTotal == 1)
    }

    /// Overdue reviews count in the total (cumulative semantics) but not as scheduled in 24 h.
    @Test func totalIncludesOverdue() {
        let hour = SRSEngine.floorToHour(Fixture.date)
        let overdue = ItemState(itemID: "a", stage: 1, startedAt: hour, nextReviewAt: hour.addingTimeInterval(-7200))
        let later = ItemState(itemID: "b", stage: 1, startedAt: hour, nextReviewAt: hour.addingTimeInterval(5 * 3600))
        let beyond = ItemState(itemID: "c", stage: 5, startedAt: hour, nextReviewAt: hour.addingTimeInterval(30 * 3600))
        let summary = HomeSummary(progress: nil, forecast: ReviewForecast.next24h(items: [overdue, later, beyond], now: Fixture.date))
        #expect(summary.scheduledIn24h == 1)
        #expect(summary.forecastTotal == 2)
        #expect(summary.labeledBucketIndices == [5])
    }

    @Test func emptyForecastHasNothingScheduled() {
        let summary = HomeSummary(progress: nil, forecast: ReviewForecast.next24h(items: [], now: Fixture.date))
        #expect(summary.scheduledIn24h == 0)
        #expect(summary.forecastTotal == 0)
        #expect(summary.labeledBucketIndices.isEmpty)
    }

    /// Fixture.date is 09:30 UTC on 2026-11-16.
    @Test func nextReviewDayIsRelativeToModelTime() {
        let now = Fixture.date
        let day: (TimeInterval) -> HomeNextReviewDay = {
            HomeNextReviewDay(next: now.addingTimeInterval($0 * 3600), now: now, calendar: Self.utc)
        }
        #expect(day(4) == .today)
        #expect(day(14) == .today)      // 23:30
        #expect(day(15) == .tomorrow)   // 00:30 next day
        #expect(day(38) == .tomorrow)   // 23:30 next day
        #expect(day(39) == .later)
        #expect(day(24 * 7) == .later)
    }

    @Test func homeActionFollowsModel() throws {
        let model = AppModel.preview(defaults: Fixture.defaults())
        #expect(model.homeAction == .lessons(count: model.lessonReadyCount))
        #expect(model.currentLevelProgress != nil)
    }

    /// The waiting card's time comes from the model's (fixed) clock.
    @Test func waitingUsesModelTime() throws {
        let content = Fixture.content(itemsPerLevel: [3, 3])
        let next = Fixture.fourHoursAfterFullHour
        let model = AppModel.preview(content: content, clock: FixedClock(Fixture.date), defaults: Fixture.defaults()) { store, content, now in
            store.overwrite(Fixture.states(content, level: 1, stage: 1, nextReview: next), at: now)
        }
        #expect(model.homeAction == .waiting(nextReview: next))
        #expect(!model.showsSecondaryLessons)
        #expect(HomeNextReviewDay(next: next, now: model.now, calendar: Self.utc) == .today)
        let summary = HomeSummary(progress: model.currentLevelProgress, forecast: model.forecast)
        #expect(summary.labeledBucketIndices == [4])
        #expect(summary.forecastTotal == 3)
    }

    @Test func perStageCountsMatchGroups() {
        let stages = [0, 0, 1, 1, 1, 2, 4, 5, 5, 6, 7, 8, 9, 9]
        let states = stages.enumerated().map { ItemState(itemID: "i\($0.offset)", stage: $0.element) }
        let perStage = HomeSummary.stageCounts(in: states)
        #expect(perStage[0] == 2 && perStage[1] == 3 && perStage[2] == 1 && perStage[3] == 0 && perStage[4] == 1)
        #expect(perStage[5] == 2 && perStage[6] == 1 && perStage[7] == 1 && perStage[8] == 1 && perStage[9] == 2)
        #expect(perStage.values.reduce(0, +) == states.count)
        let groups = StageGroup.counts(in: states)
        for group in StageGroup.allCases {
            #expect(group.stages.reduce(0) { $0 + (perStage[$1] ?? 0) } == groups[group])
        }
    }

    @Test func onlyMultiStageGroupsExpand() {
        let expandable = StageGroup.allCases.filter(HomeStageCard.isExpandable)
        #expect(expandable == [.seedling, .plant])
    }
}
