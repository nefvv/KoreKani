import Foundation
import Testing
@testable import KoreanCore

@Suite struct SortRoundTests {
    private let words = TestSupport.fillerWords(30)

    /// The first `counts[i]` unused words go into `topics[i]`.
    private func categories(_ topics: [WordCategory], _ counts: [Int]) -> WordCategories {
        var map: [String: WordCategory] = [:]
        var next = 0
        for (topic, count) in zip(topics, counts) {
            for word in words[next..<next + count] { map[word.id] = topic }
            next += count
        }
        return WordCategories(categoryOfItem: map)
    }

    private func deal(_ seed: UInt64) -> GameDeal {
        GameDeal(words: words, locale: "de", rng: SeededGenerator(seed: seed))
    }

    @Test func tenWordsAndNoTopicDominates() throws {
        let topics = categories([.animals, .food, .body], [15, 4, 4])
        for seed in 0..<30 as Range<UInt64> {
            let round = try #require(SortRound.make(deal: deal(seed), categories: topics))
            #expect(round.entries.count == 10)
            #expect((2...3).contains(round.categories.count))
            #expect(Set(round.entries.map(\.item.id)).count == 10)
            for topic in round.categories {
                let count = round.entries.filter { $0.category == topic }.count
                #expect((3...6).contains(count))
            }
        }
    }

    @Test func fewWordsMakeAShorterRoundOrNone() throws {
        let round = try #require(SortRound.make(deal: deal(1), categories: categories([.animals, .food], [9, 3])))
        #expect(round.entries.count == 8)
        #expect(SortRound.make(deal: deal(1), categories: categories([.animals, .food], [9, 2])) == nil)
        #expect(SortRound.make(deal: deal(1), categories: categories([.animals], [9])) == nil)
    }

    @Test func answeringCountsOnceAndEnds() throws {
        var round = try #require(SortRound.make(deal: deal(2), categories: categories([.animals, .food], [6, 6])))
        while let entry = round.current {
            #expect(round.choose(entry.category) == true)
            #expect(round.choose(entry.category) == nil)
            round.advance()
        }
        #expect(round.isFinished)
        #expect(round.correctCount == round.entries.count)
        #expect(round.blossoms == 3)
        #expect(SortRound.blossoms(correct: 6, total: 10) == 2)
        #expect(SortRound.blossoms(correct: 5, total: 10) == 1)
    }

    @Test func bundledCategoriesNameExistingWords() throws {
        let content = try TestSupport.bundledContent()
        let unknown = try WordCategories.load().categoryOfItem.keys.filter { content.item(id: $0) == nil }
        #expect(unknown.isEmpty)
    }
}
