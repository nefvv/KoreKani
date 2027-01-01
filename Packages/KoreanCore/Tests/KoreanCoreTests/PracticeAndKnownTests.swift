import Testing
import Foundation
@testable import KoreanCore

@Suite struct MarkKnownTests {
    private static let now = TestSupport.referenceDate

    @Test(arguments: 0...8)
    func anyStageBecomesHarvested(stage: Int) throws {
        var state = TestSupport.state("w.a", stage: stage)
        state.correctResults = 3
        state.incorrectResults = 2
        state.userSynonyms = ["x"]
        state.userNote = "n"
        let known = try #require(SRSEngine.markKnown(state, at: Self.now))
        #expect(known.stage == 9)
        #expect(known.nextReviewAt == nil)
        #expect(known.burnedAt == Self.now)
        #expect(known.startedAt == state.startedAt)
        #expect(known.correctResults == 3)
        #expect(known.incorrectResults == 2)
        #expect(known.userSynonyms == ["x"])
        #expect(known.userNote == "n")
        #expect(known.isKnown)
    }

    @Test func alreadyHarvestedIsRefused() {
        #expect(SRSEngine.markKnown(TestSupport.state("w.a", stage: 9), at: Self.now) == nil)
    }

    @Test func familiarWordsStartAsPlants() throws {
        let familiar = try #require(SRSEngine.markFamiliar(TestSupport.state("w.a", stage: 0), at: Self.now))
        #expect(familiar.stage == 5)
        #expect(familiar.nextReviewAt == SRSEngine.nextReviewDate(forStage: 5, answeredAt: Self.now))
        #expect(familiar.startedAt == nil, "no lesson was passed")
        #expect(SRSEngine.markFamiliar(TestSupport.state("w.a", stage: 1), at: Self.now) == nil)
    }
}

@Suite struct PracticeEntriesTests {
    private static let now = TestSupport.referenceDate
    private static let items = TestSupport.fillerWords(30)
    private static let content = TestSupport.content(levels: [Array(items[0..<15]), Array(items[15..<30])])

    private func state(_ index: Int, stage: Int, startedDaysAgo: Double?) -> ItemState {
        var state = TestSupport.state(Self.items[index].id, stage: stage, nextReviewAt: Self.now.addingTimeInterval(TestSupport.day))
        state.startedAt = startedDaysAgo.map { Self.now.addingTimeInterval(-$0 * TestSupport.day) }
        return state
    }

    private func entries(_ kind: PracticeKind, _ states: [ItemState], seed: UInt64 = 1, limit: Int = 20) -> [ReviewEntry] {
        var rng = SeededGenerator(seed: seed)
        return SessionBuilder.practiceEntries(
            kind: kind, states: states, content: Self.content, now: Self.now,
            koreanKeyboardAvailable: true, preferTiles: false, limit: limit, using: &rng
        )
    }

    @Test func recentTakesLessonsOfTheLastSevenDaysInReview() {
        let states = [
            state(0, stage: 1, startedDaysAgo: 0.5),
            state(1, stage: 4, startedDaysAgo: 6.9),
            state(2, stage: 2, startedDaysAgo: 7.1),   // too old
            state(3, stage: 9, startedDaysAgo: 1),     // harvested
            state(4, stage: 0, startedDaysAgo: nil),   // not started
            state(5, stage: 3, startedDaysAgo: 7),     // exactly 7 days: included
        ]
        let ids = Set(entries(.recentLessons, states).map(\.item.id))
        #expect(ids == [Self.items[0].id, Self.items[1].id, Self.items[5].id])
        #expect(SessionBuilder.practiceCandidates(kind: .recentLessons, states: states, now: Self.now).count == 3)
    }

    @Test func recentUsesThePlanOfTheStage() throws {
        let entry = try #require(entries(.recentLessons, [state(0, stage: 1, startedDaysAgo: 1)]).first)
        #expect(entry.plan == FacetPlanner.plan(stage: 1, koreanKeyboardAvailable: true, preferTiles: false))
    }

    @Test func harvestedTakesStageNineWithTheStageEightPlan() throws {
        let states = [state(0, stage: 9, startedDaysAgo: 100), state(1, stage: 8, startedDaysAgo: 100)]
        let result = entries(.harvested, states)
        #expect(result.map(\.item.id) == [Self.items[0].id])
        #expect(result[0].plan == FacetPlanner.plan(stage: 8, koreanKeyboardAvailable: true, preferTiles: false))
        #expect(!result[0].plan.isEmpty)
    }

    // MARK: Difficult words (R26)

    private func answered(_ index: Int, stage: Int = 3, right: Int, wrong: Int) -> ItemState {
        var state = state(index, stage: stage, startedDaysAgo: 30)
        state.correctResults = right
        state.incorrectResults = wrong
        return state
    }

    @Test(arguments: [
        (3, 0, 1, false),  // one slip is not a pattern
        (3, 0, 2, true),
        (3, 4, 2, true),   // exactly a third
        (3, 5, 2, false),  // right often enough by now
        (8, 6, 3, true),
        (9, 0, 5, false),  // harvested
        (0, 0, 5, false),  // no lesson yet
    ])
    func difficultNeedsAPattern(stage: Int, right: Int, wrong: Int, expected: Bool) {
        #expect(answered(0, stage: stage, right: right, wrong: wrong).isDifficult == expected)
    }

    @Test func difficultWordsComeMostMissedFirst() {
        let states = [
            answered(0, right: 2, wrong: 2), answered(1, right: 0, wrong: 1), answered(2, right: 3, wrong: 5),
            answered(3, right: 1, wrong: 2), answered(4, right: 2, wrong: 2),
        ]
        let ids = SessionBuilder.practiceCandidates(kind: .difficult, states: states, now: Self.now).map(\.itemID)
        #expect(ids == [2, 3, 0, 4].map { Self.items[$0].id })
        #expect(Set(entries(.difficult, states).map(\.item.id)) == Set(ids))
    }

    @Test func isCappedAndRandomButDeterministic() {
        let states = (0..<30).map { state($0, stage: 9, startedDaysAgo: 50) }
        let a = entries(.harvested, states, seed: 4)
        let b = entries(.harvested, states, seed: 4)
        let c = entries(.harvested, states, seed: 5)
        #expect(a.count == 20)
        #expect(Set(a.map(\.item.id)).count == 20)
        #expect(a.map(\.item.id) == b.map(\.item.id))
        #expect(Set(a.map(\.item.id)) != Set(c.map(\.item.id)))
    }

    @Test func emptyWhenNothingFits() {
        #expect(entries(.harvested, [state(0, stage: 3, startedDaysAgo: 1)]).isEmpty)
    }
}
