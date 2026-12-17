import Foundation
import KoreanCore
import Testing
@testable import KoreKani

/// Design §15: the day's counts tell real reviews and passed lessons from skips, placement and
/// relearns. The V1 → V2 migration is covered by `SchemaMigrationTests`.
@MainActor
struct LearningLockCountsTests {
    private let date = Fixture.date
    private let content = Fixture.content(itemsPerLevel: [10])

    private func id(_ index: Int) -> String { Fixture.itemID(level: 1, index: index) }

    private func makeStore() throws -> ProgressStore {
        let store = try Fixture.store(content)
        store.reconcile(at: date)
        return store
    }

    @Test func realReviewsCountButSkipsAndRelearnsDoNot() throws {
        let store = try makeStore()
        store.overwrite([
            ItemState(itemID: id(0), stage: 2, nextReviewAt: date),
            ItemState(itemID: id(1), stage: 3, nextReviewAt: date),
            ItemState(itemID: id(2), stage: 8, nextReviewAt: date),
            ItemState(itemID: id(3), stage: 8, nextReviewAt: date),
            ItemState(itemID: id(4), stage: 9, burnedAt: date),
        ], at: date)
        store.save(result: ItemResult(itemID: id(0), stageBefore: 2, incorrectAnswers: 0), at: date)
        store.save(result: ItemResult(itemID: id(1), stageBefore: 3, incorrectAnswers: 2), at: date)
        // The same shape as a review of 8 → 9, but a skip: it must not count.
        store.markKnown(itemIDs: [id(3), id(5)], at: date)
        store.relearn(itemID: id(4), at: date)

        #expect(store.learningDayCounts(since: date) == LearningDayCounts(reviews: 2, lessons: 0))
    }

    @Test func lessonsCountOnlyWhenPassedAndNotWhenSkipped() throws {
        let store = try makeStore()
        store.passLesson(itemID: id(0), at: date)
        store.passLesson(itemID: id(1), at: date)
        store.markKnown(itemIDs: [id(2)], at: date)
        store.markLevelsKnown(through: 1, at: date)

        #expect(store.learningDayCounts(since: date) == LearningDayCounts(reviews: 0, lessons: 2))
    }

    @Test func onlyWorkSinceTheDayStartCounts() throws {
        let store = try makeStore()
        let yesterday = date.addingTimeInterval(-86_400)
        store.overwrite([ItemState(itemID: id(0), stage: 2, nextReviewAt: yesterday)], at: yesterday)
        store.save(result: ItemResult(itemID: id(0), stageBefore: 2, incorrectAnswers: 0), at: yesterday)
        store.passLesson(itemID: id(1), at: yesterday)
        #expect(store.learningDayCounts(since: date) == LearningDayCounts())
        #expect(store.learningDayCounts(since: yesterday) == LearningDayCounts(reviews: 1, lessons: 1))
    }
}
