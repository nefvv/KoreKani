import Testing
import Foundation
@testable import KoreanCore

/// Content plan v2 (content.md §5): about 5000 words in 100 levels. Guards the paths that
/// grow with the word count. Limits are generous (debug build, slow CI machines).
@Suite struct ScaleTests {
    /// 100 levels × 52 synthetic words, distinct ids per level.
    static let content: Content = {
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        let levels = (0..<100).map { level in
            TestSupport.fillerWords(52, prefix: "x" + String(letters[level / 26]) + String(letters[level % 26]))
        }
        return TestSupport.content(levels: levels)
    }()

    @Test func validatorStaysFast() {
        let elapsed = ContinuousClock().measure {
            _ = ContentValidator.validate(manifest: Self.content.manifest, levels: Self.content.levels)
        }
        #expect(elapsed < .seconds(10), "validate took \(elapsed)")
    }

    @Test func multipleChoiceReviewsStayFast() {
        let states = Self.content.allItems.map { TestSupport.state($0.id, stage: 2) }
        let elapsed = ContinuousClock().measure {
            let entries = SessionBuilder.reviewEntries(
                states: states, content: Self.content, now: TestSupport.referenceDate,
                koreanKeyboardAvailable: true, preferTiles: false
            )
            var session = ReviewSession(
                entries: Array(entries.prefix(20)),
                context: SessionBuilder.context(states: states, content: Self.content),
                rng: SeededGenerator(seed: 1)
            )
            while let question = session.current {
                session.submit(.choice(itemID: question.itemID))
                session.advance()
            }
        }
        #expect(elapsed < .seconds(3), "20 questions took \(elapsed)")
    }

    /// A learner who knows every word up to `known`: questions asked and the placement.
    @Test(arguments: [(0, 5), (20, 40), (50, 50), (90, 60), (100, 45)])
    func placementStaysShort(known: Int, maxQuestions: Int) {
        var test = PlacementTest(levels: Self.content.levels, locale: "de", rng: SeededGenerator(seed: 9))
        var asked = 0
        while let question = test.current {
            asked += 1
            let knows = (Self.content.levelNumber(ofItem: question.itemID) ?? 0) <= known
            switch question.mode {
            case .multipleChoice: test.submit(.choice(itemID: knows ? question.itemID : "none"))
            default: test.submit(.text(knows ? question.item.meaning(for: "de").primary : "falsch"))
            }
            test.advance()
        }
        let placed = test.passedLevels.last ?? 0
        #expect(asked <= maxQuestions, "asked \(asked)")
        #expect(placed <= known && known - placed < PlacementTest.precision)
    }
}
