import Foundation
import Testing
@testable import KoreanCore

@Suite struct StoryRoundTests {
    private let noTopics = WordCategories(categoryOfItem: [:])

    private func deal(_ words: [ContentItem], _ seed: UInt64 = 1) -> GameDeal {
        GameDeal(words: words, locale: "de", rng: SeededGenerator(seed: seed))
    }

    /// "가0에 가1에 …": one line per word, the word is the gap and "에" its particle.
    private func story(_ id: String, _ words: [ContentItem]) -> Story {
        Story(id: id, title: ["de": id], lines: words.map {
            Story.Line(ko: [.init("저는 "), .init($0.korean, item: $0.id), .init("에 가요.")], translation: ["de": $0.id])
        })
    }

    // MARK: - Shipped stories

    @Test func shippedStoriesMatchTheWordList() throws {
        let content = try TestSupport.bundledContent()
        let stories = try Story.loadAll()
        #expect(stories.count >= 24)
        #expect(Set(stories.map(\.id)).count == stories.count)
        for story in stories {
            let marked = story.lines.flatMap(\.ko).filter { $0.item != nil }
            #expect(marked.count >= 8, "\(story.id)")
            #expect(Set(marked.map(\.text)).count == marked.count, "\(story.id): a gap text twice")
            #expect(story.title["de"]?.isEmpty == false)
            for line in story.lines { #expect(line.translation["de"]?.isEmpty == false, "\(story.id)") }
            for piece in marked {
                let item = try #require(content.item(id: piece.item ?? ""), "\(story.id): \(piece.text)")
                #expect(ExampleHighlighter.range(of: item.korean, in: piece.text) != nil, "\(story.id): \(piece.text)")
            }
        }
    }

    /// Beginners get a story early, and everyone who knows the first 30 levels can play them all.
    @Test func storiesFitTheLevels() throws {
        let content = try TestSupport.bundledContent()
        let stories = try Story.loadAll()
        let topics = try WordCategories.load()
        func playable(levels: Int) -> Int {
            var played: [String] = []
            let words = content.levels.prefix(levels).flatMap(\.items)
            while let round = StoryRound.make(deal: deal(words), stories: stories, categories: topics, played: played),
                  !played.contains(round.storyID) {
                #expect((StoryRound.minimumGaps...StoryRound.gapCount).contains(round.gaps.count))
                #expect(Set(round.bank).count == round.bank.count)
                #expect(round.gaps.allSatisfy { round.bank.contains($0.answer) })
                played.append(round.storyID)
            }
            return played.count
        }
        #expect(playable(levels: 3) >= 3)
        #expect(playable(levels: 30) == stories.count)
    }

    // MARK: - Choosing

    @Test func aStoryNeedsFourLearnedWords() {
        let words = TestSupport.fillerWords(8)
        let made = { (learned: Int) in
            StoryRound.make(
                deal: self.deal(Array(words.prefix(learned))), stories: [self.story("a", words)],
                categories: self.noTopics, played: []
            )
        }
        #expect(made(3) == nil)
        #expect(made(4)?.gaps.count == 4)
        #expect(made(8)?.gaps.count == 6)
    }

    @Test func newStoriesComeFirstThenTheOldest() {
        let words = TestSupport.fillerWords(6)
        let stories = ["a", "b", "c"].map { story($0, words) }
        func next(_ played: [String]) -> String? {
            StoryRound.make(deal: deal(words), stories: stories, categories: noTopics, played: played)?.storyID
        }
        #expect(next(["a", "c"]) == "b")
        #expect(next(["b", "c", "a"]) == "b")
        #expect(next(["c", "b", "a"]) == "c")
    }

    @Test func extraWordsHaveATopicOfTheirOwn() throws {
        let words = TestSupport.fillerWords(10)
        var topics = Dictionary(uniqueKeysWithValues: words.prefix(6).map { ($0.id, WordCategory.food) })
        topics[words[6].id] = .food
        topics[words[7].id] = .animals
        topics[words[8].id] = .animals
        topics[words[9].id] = .places
        let round = try #require(StoryRound.make(
            deal: deal(words), stories: [story("a", Array(words.prefix(6)))],
            categories: WordCategories(categoryOfItem: topics), played: []
        ))
        #expect(Set(round.bank) == Set((Array(words.prefix(6)) + [words[7], words[9]]).map(\.korean)))
    }

    // MARK: - Playing

    private func round() throws -> StoryRound {
        let words = TestSupport.fillerWords(4)
        return try #require(StoryRound.make(
            deal: deal(words), stories: [story("a", words)], categories: noTopics, played: []
        ))
    }

    @Test func aGapStaysWithItsParticle() throws {
        let round = try round()
        #expect(round.lines[1].tokens == [[.text("저는")], [.gap(1), .text("에")], [.text("가요.")]])
        #expect(round.lines[1].sentence == "저는 \(round.gaps[1].answer)에 가요.")
    }

    @Test func wordsGoIntoTheSelectedGapAndBack() throws {
        var round = try round()
        let answers = round.gaps.map(\.answer)
        round.place(answers[0])
        #expect(round.selected == 1)
        round.select(3)
        round.place(answers[0])
        #expect(round.gaps[3].placed == nil, "a used word cannot be placed twice")
        round.place(answers[1])
        #expect(round.gaps[3].placed == answers[1])
        #expect(round.selected == 1, "on to the next empty gap, from the start again")
        round.select(3)
        #expect(!round.isUsed(answers[1]))
        #expect(round.selected == 3)
        let early = round.check()
        #expect(!early, "gaps are still empty")
        #expect(round.progress == 0.25)
    }

    @Test func theCheckCountsAndEndsTheRound() throws {
        var round = try round()
        let answers = round.gaps.map(\.answer)
        for word in [answers[0], answers[1], answers[3], answers[2]] { round.place(word) }
        #expect(round.isFull)
        #expect(round.selected == nil)
        let checked = round.check()
        #expect(checked)
        #expect(round.correctCount == 2)
        #expect(round.blossoms == 1)
        let again = round.check()
        #expect(!again)
        round.select(2)
        #expect(round.gaps[2].placed == answers[3], "nothing changes after the check")
    }
}
