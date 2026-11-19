import Testing
import Foundation
@testable import KoreanCore

@Suite struct PlacementTestTests {
    /// Three levels of 6 words each; level 3 is the last.
    private static let levels: [[ContentItem]] = [
        TestSupport.fillerWords(6, prefix: "pa"),
        TestSupport.fillerWords(6, prefix: "pb", wordClass: .verb),
        TestSupport.fillerWords(6, prefix: "pc", wordClass: .adjective),
    ]
    private static let content = TestSupport.content(levels: levels)

    private func makeTest(content: Content = content, seed: UInt64 = 7) -> PlacementTest {
        PlacementTest(levels: content.levels, locale: "de", rng: SeededGenerator(seed: seed))
    }

    private func rightAnswer(_ question: Question) -> Answer {
        switch question.mode {
        case .multipleChoice: .choice(itemID: question.itemID)
        default: .text(question.item.meaning(for: "de").primary)
        }
    }

    private func wrongAnswer(_ question: Question) throws -> Answer {
        switch question.mode {
        case .multipleChoice:
            let option = try #require(question.options.first { $0.itemID != question.itemID })
            return .choice(itemID: option.itemID)
        default:
            return .text("völlig falsch")
        }
    }

    /// Answers right until the level changes or the test ends.
    private func passCurrentLevel(_ test: inout PlacementTest) {
        let level = test.currentLevel
        while test.phase == .asking, test.currentLevel == level {
            test.submit(rightAnswer(test.current!))
            test.advance()
        }
    }

    @Test func startsAtLevelOneWithMultipleChoiceMeaning() throws {
        let test = makeTest()
        let question = try #require(test.current)
        #expect(test.currentLevel == 1)
        #expect(test.phase == .asking)
        #expect(question.facet == .meaning)
        #expect(question.mode == .multipleChoice)
        #expect(question.prompt == question.item.korean)
        #expect(question.options.count == 4)
        #expect(Self.levels[0].contains { $0.id == question.itemID })
    }

    @Test func fourRightPassesTheLevelAndMovesOn() {
        var test = makeTest()
        for _ in 0..<4 {
            #expect(test.currentLevel == 1)
            test.submit(rightAnswer(test.current!))
            test.advance()
        }
        #expect(test.passedLevels == [1])
        #expect(test.currentLevel == 2)
        #expect(test.current.map { q in Self.levels[1].contains { $0.id == q.itemID } } == true)
    }

    @Test func oneWrongStillPassesWithFourRight() throws {
        var test = makeTest()
        test.submit(try wrongAnswer(test.current!))
        test.advance()
        for _ in 0..<4 {
            test.submit(rightAnswer(test.current!))
            test.advance()
        }
        #expect(test.passedLevels == [1])
        #expect(test.currentLevel == 2)
    }

    @Test func secondWrongFailsTheLevelAndEndsTheTest() throws {
        var test = makeTest()
        passCurrentLevel(&test)
        #expect(test.currentLevel == 2)
        test.submit(try wrongAnswer(test.current!))
        test.advance()
        test.submit(try wrongAnswer(test.current!))
        test.advance()
        #expect(test.phase == .finished)
        #expect(test.current == nil)
        #expect(test.passedLevels == [1])
        #expect(test.startLevel == 2)
    }

    @Test func switchesToTypingAfterThreeRightInARowAndStays() throws {
        var test = makeTest()
        for _ in 0..<3 {
            #expect(test.current?.mode == .multipleChoice)
            test.submit(rightAnswer(test.current!))
            test.advance()
        }
        #expect(test.current?.mode == .typingGerman)
        #expect(test.current?.options.isEmpty == true)
        test.submit(try wrongAnswer(test.current!))
        test.advance()
        #expect(test.current?.mode == .typingGerman)
    }

    @Test func aWrongAnswerResetsTheStreak() throws {
        var test = makeTest()
        test.submit(rightAnswer(test.current!)); test.advance()
        test.submit(rightAnswer(test.current!)); test.advance()
        test.submit(try wrongAnswer(test.current!)); test.advance()
        // 2 right + 1 wrong in level 1: still multiple choice.
        #expect(test.current?.mode == .multipleChoice)
    }

    @Test func typedAnswersUseTheGermanChecker() throws {
        var test = makeTest()
        passCurrentLevel(&test)
        let question = try #require(test.current)
        #expect(question.mode == .typingGerman)
        // "Wort xy" with one typo is within tolerance.
        let primary = question.item.meaning(for: "de").primary
        let outcome = test.submit(.text(String(primary.dropLast()) + "q"))
        #expect(outcome?.isCorrect == true)
    }

    @Test func wrongScriptIsARetryWithoutCounting() throws {
        var test = makeTest()
        passCurrentLevel(&test)
        let question = try #require(test.current)
        #expect(test.submit(.text("물")) == .wrongScript)
        #expect(test.phase == .asking)
        #expect(test.current == question)
        #expect(test.lastOutcome == nil)
    }

    @Test func submitOutsideAskingIsRefused() {
        var test = makeTest()
        test.submit(rightAnswer(test.current!))
        #expect(test.phase == .feedback)
        #expect(test.submit(rightAnswer(test.current!)) == nil)
    }

    @Test func passingEveryLevelHasNoStartLevel() {
        var test = makeTest()
        while test.phase == .asking { passCurrentLevel(&test) }
        #expect(test.phase == .finished)
        #expect(test.passedLevels == [1, 2, 3])
        #expect(test.startLevel == nil)
        #expect(test.progress == 1)
    }

    @Test func endingEarlyKeepsDecidedLevelsOnly() {
        var test = makeTest()
        passCurrentLevel(&test)
        test.submit(rightAnswer(test.current!))
        test.end()
        #expect(test.phase == .finished)
        #expect(test.passedLevels == [1])
        #expect(test.startLevel == 2)
    }

    @Test func smallLevelAsksAllItsWordsAndNeedsAllButOne() throws {
        let small = TestSupport.content(levels: [TestSupport.fillerWords(3, prefix: "sm"), TestSupport.fillerWords(6, prefix: "nx")])
        var test = makeTest(content: small)
        // 3 words: pass mark 3, so a single wrong answer fails.
        test.submit(try wrongAnswer(test.current!))
        test.advance()
        #expect(test.phase == .finished)
        #expect(test.passedLevels.isEmpty)
        #expect(test.startLevel == 1)
    }

    @Test func asksDistinctWordsWithinALevel() {
        var test = makeTest()
        var asked: [String] = []
        test.submit(.choice(itemID: "none")); test.advance()
        while test.phase == .asking, test.currentLevel == 1 {
            asked.append(test.current!.itemID)
            test.submit(rightAnswer(test.current!))
            test.advance()
        }
        #expect(Set(asked).count == asked.count)
    }

    @Test func isDeterministicWithASeed() {
        let a = makeTest(seed: 3).current?.itemID
        let b = makeTest(seed: 3).current?.itemID
        #expect(a == b)
    }

    @Test func emptyContentIsFinishedAtOnce() {
        let test = PlacementTest(levels: [], locale: "de", rng: SeededGenerator(seed: 1))
        #expect(test.phase == .finished)
        #expect(test.startLevel == nil)
    }
}
