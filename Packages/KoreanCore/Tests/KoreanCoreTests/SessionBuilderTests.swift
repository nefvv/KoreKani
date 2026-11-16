import Testing
import Foundation
@testable import KoreanCore

@Suite struct SessionBuilderTests {
    private static let now = TestSupport.referenceDate

    private static let items = TestSupport.fillerWords(6)
    private static let content = TestSupport.content(levels: [Array(items[0..<3]), Array(items[3..<6])])

    private func ids(_ items: [ContentItem]) -> [String] { items.map(\.id) }

    // MARK: lessonBatch

    @Test func lessonBatchTakesStageZeroInContentOrder() {
        let states = [
            TestSupport.state(Self.items[4].id, stage: 0),
            TestSupport.state(Self.items[1].id, stage: 0),
            TestSupport.state(Self.items[0].id, stage: 2),
            TestSupport.state(Self.items[3].id, stage: 0),
        ]
        let batch = SessionBuilder.lessonBatch(states: states, content: Self.content, batchSize: 10)
        #expect(ids(batch) == [Self.items[1].id, Self.items[3].id, Self.items[4].id])
    }

    @Test func lessonBatchIsLimitedToBatchSize() {
        let states = Self.items.reversed().map { TestSupport.state($0.id, stage: 0) }
        let batch = SessionBuilder.lessonBatch(states: states, content: Self.content, batchSize: 4)
        #expect(ids(batch) == Self.items.prefix(4).map(\.id))
    }

    @Test(arguments: [0, -3])
    func lessonBatchOfZeroOrLessIsEmpty(size: Int) {
        let states = Self.items.map { TestSupport.state($0.id, stage: 0) }
        #expect(SessionBuilder.lessonBatch(states: states, content: Self.content, batchSize: size).isEmpty)
    }

    @Test func lessonBatchLargerThanAvailableReturnsAll() {
        let states = [TestSupport.state(Self.items[2].id, stage: 0)]
        #expect(ids(SessionBuilder.lessonBatch(states: states, content: Self.content, batchSize: 50)) == [Self.items[2].id])
    }

    @Test func lessonBatchSkipsStatesWithoutContentItem() {
        let states = [TestSupport.state("w.gone", stage: 0), TestSupport.state(Self.items[0].id, stage: 0)]
        #expect(ids(SessionBuilder.lessonBatch(states: states, content: Self.content, batchSize: 5)) == [Self.items[0].id])
    }

    @Test func lessonBatchWithNoStatesIsEmpty() {
        #expect(SessionBuilder.lessonBatch(states: [], content: Self.content, batchSize: 5).isEmpty)
    }

    // MARK: reviewEntries

    @Test func reviewEntriesContainOnlyDueItemsInContentOrder() {
        let states = [
            TestSupport.state(Self.items[4].id, stage: 2, nextReviewAt: Self.now),
            TestSupport.state(Self.items[1].id, stage: 1, nextReviewAt: Self.now.addingTimeInterval(-TestSupport.hour)),
            TestSupport.state(Self.items[2].id, stage: 3, nextReviewAt: Self.now.addingTimeInterval(1)),
            TestSupport.state(Self.items[0].id, stage: 0),
            TestSupport.state(Self.items[3].id, stage: 9),
        ]
        let entries = SessionBuilder.reviewEntries(
            states: states, content: Self.content, now: Self.now, koreanKeyboardAvailable: true, preferTiles: false
        )
        #expect(entries.map(\.item.id) == [Self.items[1].id, Self.items[4].id])
        #expect(entries.map(\.state.stage) == [1, 2])
    }

    @Test func reviewEntriesCarryTheStateAndPlan() {
        var state = TestSupport.state(Self.items[0].id, stage: 5)
        state.userSynonyms = ["Zeug"]
        let withKeyboard = SessionBuilder.reviewEntries(
            states: [state], content: Self.content, now: Self.now, koreanKeyboardAvailable: true, preferTiles: false
        )
        #expect(withKeyboard.first?.state == state)
        #expect(withKeyboard.first?.plan == FacetPlanner.plan(stage: 5, koreanKeyboardAvailable: true, preferTiles: false))
        let tiles = SessionBuilder.reviewEntries(
            states: [state], content: Self.content, now: Self.now, koreanKeyboardAvailable: true, preferTiles: true
        )
        #expect(tiles.first?.plan.last?.mode == .syllableTiles)
        let noKeyboard = SessionBuilder.reviewEntries(
            states: [state], content: Self.content, now: Self.now, koreanKeyboardAvailable: false, preferTiles: false
        )
        #expect(noKeyboard.first?.plan.last?.mode == .syllableTiles)
    }

    @Test func reviewEntriesSkipStatesWithoutContentItem() {
        let states = [TestSupport.state("w.gone", stage: 2), TestSupport.state(Self.items[0].id, stage: 2)]
        let entries = SessionBuilder.reviewEntries(
            states: states, content: Self.content, now: Self.now, koreanKeyboardAvailable: true, preferTiles: false
        )
        #expect(entries.map(\.item.id) == [Self.items[0].id])
    }

    @Test func reviewEntriesAreEmptyWhenNothingIsDue() {
        let states = [TestSupport.state(Self.items[0].id, stage: 2, nextReviewAt: Self.now.addingTimeInterval(TestSupport.day))]
        #expect(SessionBuilder.reviewEntries(
            states: states, content: Self.content, now: Self.now, koreanKeyboardAvailable: true, preferTiles: false
        ).isEmpty)
    }

    // MARK: context

    @Test func contextHoldsLocaleItemsWithStateInContentOrderAndTheirStages() {
        let states = [
            TestSupport.state(Self.items[3].id, stage: 4),
            TestSupport.state("w.gone", stage: 1),
            TestSupport.state(Self.items[0].id, stage: 0),
        ]
        let context = SessionBuilder.context(states: states, content: Self.content)
        #expect(context.locale == "de")
        #expect(ids(context.unlockedItems) == [Self.items[0].id, Self.items[3].id])
        #expect(context.stages == [Self.items[0].id: 0, Self.items[3].id: 4])
    }

    @Test func contextOfNoStatesIsEmpty() {
        let context = SessionBuilder.context(states: [], content: Self.content)
        #expect(context.unlockedItems.isEmpty)
        #expect(context.stages.isEmpty)
    }

    @Test func bundledContentWorksEndToEnd() throws {
        let content = try TestSupport.bundledContent()
        let level1 = try #require(content.level(number: 1))
        let states = level1.items.map { TestSupport.state($0.id, stage: 0) }
        let batch = SessionBuilder.lessonBatch(states: states, content: content, batchSize: 5)
        #expect(ids(batch) == level1.items.prefix(5).map(\.id))
        #expect(SessionBuilder.context(states: states, content: content).unlockedItems.count == level1.items.count)
    }
}
