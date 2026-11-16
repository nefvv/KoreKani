import Testing
import Foundation
@testable import KoreanCore

@Suite struct LevelUnlockerTests {
    /// Level `n` gets `sizes[n-1]` items with ids "w.<prefix>L<n>…".
    private func content(sizes: [Int]) -> Content {
        let levels = sizes.enumerated().map { index, size in
            TestSupport.fillerWords(size, prefix: "l\(index + 1)x")
        }
        return TestSupport.content(levels: levels)
    }

    private func states(_ content: Content, level: Int, known: Int, stage: Int = 5) -> [ItemState] {
        guard let items = content.level(number: level)?.items else { return [] }
        return items.enumerated().map { index, item in
            TestSupport.state(item.id, stage: index < known ? stage : 1)
        }
    }

    // MARK: threshold

    @Test(arguments: [(0, 0), (1, 1), (2, 2), (5, 5), (10, 9), (15, 14), (20, 18), (25, 23), (30, 27), (100, 90)])
    func threshold(count: Int, expected: Int) {
        #expect(LevelUnlocker.threshold(itemCount: count) == expected)
    }

    // MARK: progress

    @Test func progressCountsKnownItemsOfTheLevel() throws {
        let content = content(sizes: [20, 10])
        var all = states(content, level: 1, known: 7)
        all += states(content, level: 2, known: 10)
        let info = try #require(LevelUnlocker.progress(level: 1, states: all, content: content))
        #expect(info == LevelProgressInfo(level: 1, knownCount: 7, threshold: 18, itemCount: 20))
        #expect(!info.isThresholdMet)
        let second = try #require(LevelUnlocker.progress(level: 2, states: all, content: content))
        #expect(second.knownCount == 10)
        #expect(second.threshold == 9)
        #expect(second.isThresholdMet)
    }

    @Test func progressOfUnknownLevelIsNil() {
        #expect(LevelUnlocker.progress(level: 3, states: [], content: content(sizes: [5])) == nil)
    }

    @Test func progressWithoutStatesIsZero() throws {
        let info = try #require(LevelUnlocker.progress(level: 1, states: [], content: content(sizes: [20])))
        #expect(info.knownCount == 0)
        #expect(info.fraction == 0)
    }

    @Test func progressTreatsStage4AsUnknownAndStage9AsKnown() throws {
        let content = content(sizes: [3])
        let items = content.levels[0].items
        let all = [
            TestSupport.state(items[0].id, stage: 4),
            TestSupport.state(items[1].id, stage: 5),
            TestSupport.state(items[2].id, stage: 9),
        ]
        #expect(try #require(LevelUnlocker.progress(level: 1, states: all, content: content)).knownCount == 2)
    }

    @Test func progressFractionIsCappedAtOne() {
        #expect(LevelProgressInfo(level: 1, knownCount: 20, threshold: 18, itemCount: 20).fraction == 1)
        #expect(LevelProgressInfo(level: 1, knownCount: 9, threshold: 18, itemCount: 20).fraction == 0.5)
        #expect(LevelProgressInfo(level: 1, knownCount: 0, threshold: 0, itemCount: 0).fraction == 1)
    }

    // MARK: highestUnlockedLevel

    @Test func highestUnlockedLevelIgnoresMissingLevels() {
        let content = content(sizes: [3, 3, 3])
        #expect(LevelUnlocker.highestUnlockedLevel(unlockedLevels: [1, 2, 7], content: content) == 2)
        #expect(LevelUnlocker.highestUnlockedLevel(unlockedLevels: [1], content: content) == 1)
        #expect(LevelUnlocker.highestUnlockedLevel(unlockedLevels: [], content: content) == nil)
        #expect(LevelUnlocker.highestUnlockedLevel(unlockedLevels: [8, 9], content: content) == nil)
    }

    // MARK: evaluate

    @Test func twentyItemsThresholdEighteen() {
        let content = content(sizes: [20, 5])
        let below = LevelUnlocker.evaluate(unlockedLevels: [1], states: states(content, level: 1, known: 17), content: content)
        #expect(below == .init(levelsToUnlock: [], lastLevelComplete: false))
        let met = LevelUnlocker.evaluate(unlockedLevels: [1], states: states(content, level: 1, known: 18), content: content)
        #expect(met == .init(levelsToUnlock: [2], lastLevelComplete: false))
    }

    @Test func fifteenItemsThresholdFourteen() {
        let content = content(sizes: [15, 5])
        #expect(LevelUnlocker.evaluate(unlockedLevels: [1], states: states(content, level: 1, known: 13), content: content).levelsToUnlock.isEmpty)
        #expect(LevelUnlocker.evaluate(unlockedLevels: [1], states: states(content, level: 1, known: 14), content: content).levelsToUnlock == [2])
    }

    @Test func levelStaysUnlockedWhenAnItemDropsBelowFive() {
        let content = content(sizes: [20, 5])
        var all = states(content, level: 1, known: 18)
        all[0].stage = 3
        let result = LevelUnlocker.evaluate(unlockedLevels: [1, 2], states: all, content: content)
        #expect(result == .init(levelsToUnlock: [], lastLevelComplete: false))
    }

    @Test func lastLevelCompleteUnlocksNothing() {
        let content = content(sizes: [5, 20])
        let all = states(content, level: 1, known: 5) + states(content, level: 2, known: 18)
        let result = LevelUnlocker.evaluate(unlockedLevels: [1, 2], states: all, content: content)
        #expect(result == .init(levelsToUnlock: [], lastLevelComplete: true))
    }

    @Test func lastLevelNotYetComplete() {
        let content = content(sizes: [5, 20])
        let all = states(content, level: 2, known: 17)
        let result = LevelUnlocker.evaluate(unlockedLevels: [1, 2], states: all, content: content)
        #expect(result == .init(levelsToUnlock: [], lastLevelComplete: false))
    }

    @Test func singleLevelContentCanBeComplete() {
        let content = content(sizes: [10])
        let result = LevelUnlocker.evaluate(unlockedLevels: [1], states: states(content, level: 1, known: 9), content: content)
        #expect(result == .init(levelsToUnlock: [], lastLevelComplete: true))
    }

    @Test func multiLevelJump() {
        let content = content(sizes: [10, 10, 10, 10])
        let all = states(content, level: 1, known: 9) + states(content, level: 2, known: 10) + states(content, level: 3, known: 9)
        let result = LevelUnlocker.evaluate(unlockedLevels: [1], states: all, content: content)
        #expect(result == .init(levelsToUnlock: [2, 3, 4], lastLevelComplete: false))
    }

    @Test func multiLevelJumpToTheEndCompletesTheLastLevel() {
        let content = content(sizes: [10, 10, 10])
        let all = (1...3).flatMap { states(content, level: $0, known: 10) }
        let result = LevelUnlocker.evaluate(unlockedLevels: [1], states: all, content: content)
        #expect(result == .init(levelsToUnlock: [2, 3], lastLevelComplete: true))
    }

    @Test func contentThatGainedALevelUnlocksIt() {
        let content = content(sizes: [10, 10, 10])
        let all = states(content, level: 1, known: 10) + states(content, level: 2, known: 10)
        let result = LevelUnlocker.evaluate(unlockedLevels: [1, 2], states: all, content: content)
        #expect(result == .init(levelsToUnlock: [3], lastLevelComplete: false))
    }

    @Test func gainedLevelCanCompleteRightAway() {
        let content = content(sizes: [10, 10])
        let all = states(content, level: 1, known: 10) + states(content, level: 2, known: 10)
        let result = LevelUnlocker.evaluate(unlockedLevels: [1], states: all, content: content)
        #expect(result == .init(levelsToUnlock: [2], lastLevelComplete: true))
    }

    @Test func unlockedLevelNumbersMissingFromContentAreIgnored() {
        let content = content(sizes: [10, 10])
        let all = states(content, level: 1, known: 10)
        let result = LevelUnlocker.evaluate(unlockedLevels: [1, 5], states: all, content: content)
        #expect(result == .init(levelsToUnlock: [2], lastLevelComplete: false))
    }

    @Test func onlyUnknownLevelsUnlockedGivesNothing() {
        let content = content(sizes: [10, 10])
        let result = LevelUnlocker.evaluate(unlockedLevels: [4], states: states(content, level: 1, known: 10), content: content)
        #expect(result == .init(levelsToUnlock: [], lastLevelComplete: false))
    }

    @Test func noUnlockedLevelGivesNothing() {
        let content = content(sizes: [10, 10])
        let result = LevelUnlocker.evaluate(unlockedLevels: [], states: states(content, level: 1, known: 10), content: content)
        #expect(result == .init(levelsToUnlock: [], lastLevelComplete: false))
    }

    @Test func statesOfItemsNotInContentAreIgnored() {
        let content = content(sizes: [20, 5])
        var all = states(content, level: 1, known: 17)
        all += (0..<10).map { TestSupport.state("w.ghost\($0)", stage: 9) }
        let result = LevelUnlocker.evaluate(unlockedLevels: [1], states: all, content: content)
        #expect(result.levelsToUnlock.isEmpty)
    }
}
