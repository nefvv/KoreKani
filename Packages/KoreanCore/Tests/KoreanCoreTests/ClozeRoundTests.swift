import Foundation
import Testing
@testable import KoreanCore

@Suite struct ClozeRoundTests {
    private func deal(_ words: [ContentItem], _ seed: UInt64 = 1) -> GameDeal {
        GameDeal(words: words, locale: "de", rng: SeededGenerator(seed: seed))
    }

    @Test func bundledWordsGiveFourDifferentOptions() throws {
        let content = try TestSupport.bundledContent()
        let learned = Array(content.levels.prefix(3).flatMap(\.items))
        for seed in 0..<5 as Range<UInt64> {
            let round = try #require(ClozeRound.make(deal: deal(learned, seed), unlocked: content.allItems))
            #expect(round.questions.count == 8)
            for question in round.questions {
                #expect(question.options.count == 4)
                #expect(Set(question.options).count == 4)
                #expect(question.options.contains(question.sentence.gap))
            }
        }
    }

    @Test func inflectedGapsGetInflectedOptions() throws {
        func verb(_ id: String, _ korean: String, _ sentence: String) -> ContentItem {
            TestSupport.word(id, korean, id, wordClass: .verb, examples: [Example(ko: sentence, translation: ["de": "x"])])
        }
        let words = [
            verb("a", "놀라다", "소리에 놀랐어요."), verb("b", "먹다", "밥을 많이 먹어요."),
            verb("c", "읽다", "책을 매일 읽어요."), verb("d", "앉다", "여기에 잠깐 앉아요."),
        ]
        let round = try #require(ClozeRound.make(deal: deal(words), unlocked: []))
        for question in round.questions {
            #expect(Set(question.options) == ["놀랐어요", "먹어요", "읽어요", "앉아요"])
        }
    }

    @Test func tooFewSentencesMakeNoRound() {
        #expect(ClozeRound.make(deal: deal(TestSupport.fillerWords(12)), unlocked: []) == nil)
    }
}
