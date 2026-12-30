import Foundation
import Testing
@testable import KoreanCore

@Suite struct GameFoundationTests {
    private func item(_ id: String, _ korean: String, _ sentence: String) -> ContentItem {
        ContentItem(
            id: id, korean: korean, wordClass: .noun,
            meanings: ["de": LocalizedMeaning(primary: "Schule", accepted: ["Schule"])],
            examples: [Example(ko: sentence, translation: ["de": "Ich gehe zur Schule."])]
        )
    }

    @Test func gapIsCutOutOfTheSentence() throws {
        let cloze = try #require(ClozeSentence.make(from: item("a", "학교", "저는 학교에 가요."), locale: "de"))
        #expect(cloze.before == "저는 ")
        #expect(cloze.gap == "학교")
        #expect(cloze.after == "에 가요.")
        #expect(cloze.isDictionaryForm)
        #expect(cloze.sentence == "저는 학교에 가요.")
    }

    @Test func inflectedWordIsNoDictionaryForm() throws {
        let cloze = try #require(ClozeSentence.make(from: item("a", "놀라다", "소리에 놀랐어요."), locale: "de"))
        #expect(!cloze.isDictionaryForm)
    }

    @Test func noGapWhenTheRestGivesTheWordAway() {
        #expect(ClozeSentence.make(from: item("a", "학교", "학교에서 학교까지 가요."), locale: "de") == nil)
        #expect(ClozeSentence.make(from: item("a", "학교", "학교!"), locale: "de") == nil)
    }

    @Test func mostShippedWordsHaveAGapSentence() throws {
        let items = try ContentLoader.loadBundled(preferredLanguages: ["de"]).allItems
        let gaps = items.compactMap { ClozeSentence.make(from: $0, locale: "de") }
        #expect(gaps.count > items.count * 8 / 10)
        #expect(gaps.filter(\.isDictionaryForm).count > items.count / 2)
    }

    @Test(arguments: [(3, 0, 0, GameGate.tooFewWords(missing: 7)), (50, 0, 30, .locked(remaining: 10)), (50, 4, 30, .locked(remaining: 6)),
                      (50, 0, 3, .locked(remaining: 3)), (50, 10, 30, .open), (50, 0, 0, .open)])
    func gate(learned: Int, today: Int, due: Int, expected: GameGate) {
        #expect(GameGate.evaluate(learnedWords: learned, reviewsToday: today, dueCount: due) == expected)
    }

    @Test func dealHasLearnedWordsOnlyAndDueOnesLast() throws {
        let content = try ContentLoader.loadBundled(preferredLanguages: ["de"])
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let states = content.allItems.prefix(30).enumerated().map { index, item in
            ItemState(
                itemID: item.id, stage: index < 10 ? 0 : 2, unlockedAt: now,
                nextReviewAt: index < 10 ? nil : now.addingTimeInterval(index < 20 ? -60 : 3600)
            )
        }
        let deal = GameDeal.make(states: states, content: content, now: now, rng: SeededGenerator(seed: 1))
        let ids = states.map(\.itemID)
        #expect(deal.words.count == 20)
        #expect(Set(deal.words.prefix(10).map(\.id)) == Set(ids[20..<30]))
        #expect(Set(deal.words.suffix(10).map(\.id)) == Set(ids[10..<20]))
    }

    @Test func gapSentencesOnlyInOldRecallQuestions() throws {
        let content = try ContentLoader.loadBundled(preferredLanguages: ["de"])
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        func share(stage: Int, cloze: Bool) -> Int {
            let states = content.allItems.prefix(60).map { ItemState(itemID: $0.id, stage: stage, unlockedAt: now, nextReviewAt: now) }
            let entries = SessionBuilder.reviewEntries(states: states, content: content, now: now, koreanKeyboardAvailable: true, preferTiles: false)
            var session = ReviewSession(entries: entries, context: SessionBuilder.context(states: states, content: content), rng: SeededGenerator(seed: 3), cloze: cloze)
            var count = 0
            while let question = session.current {
                if let gap = question.cloze {
                    count += 1
                    #expect(question.facet == .recall)
                    #expect(gap.gap == question.item.korean)
                }
                let answer: Answer = question.mode == .multipleChoice
                    ? .choice(itemID: question.itemID)
                    : .text(question.facet == .meaning ? question.item.meaning(for: "de").primary : question.item.korean)
                session.submit(answer)
                session.advance()
            }
            return count
        }
        #expect(share(stage: 5, cloze: false) == 0)
        #expect(share(stage: 2, cloze: true) == 0)
        #expect((8...45).contains(share(stage: 5, cloze: true)))
    }
}
