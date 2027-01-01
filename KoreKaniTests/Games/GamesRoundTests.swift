import Foundation
import KoreanCore
import Testing
@testable import KoreKani

@MainActor
private final class GamesSilentFeedback: FeedbackPlaying {
    private(set) var cues: [FeedbackCue] = []
    func play(_ cue: FeedbackCue) { cues.append(cue) }
}

@Suite @MainActor struct GamesRoundTests {
    private let content = Fixture.content(itemsPerLevel: [12])

    private func model() -> AppModel {
        AppModel.preview(content: content, clock: FixedClock(Fixture.date), defaults: Fixture.defaults()) { store, content, now in
            store.overwrite(Fixture.states(content, level: 1, stage: 3, nextReview: now.addingTimeInterval(3600)), at: now)
        }
    }

    private let topics = WordCategories(categoryOfItem: Dictionary(uniqueKeysWithValues: (0..<12).map {
        (Fixture.itemID(level: 1, index: $0), $0 < 6 ? WordCategory.animals : .food)
    }))

    /// A right answer goes on at once, so a fast second tap must not answer the next word.
    @Test func secondTapDoesNotAnswerTheNextWord() throws {
        let model = model()
        let game = SortGameModel(categories: topics, tapGuard: .seconds(60))
        let feedback = GamesSilentFeedback()
        game.deal(model)
        let category = try #require(game.round?.current?.category)
        game.choose(category, model: model, feedback: feedback)
        game.choose(category, model: model, feedback: feedback)
        #expect(game.round?.index == 1)
        #expect(game.round?.chosen == nil)
        #expect(feedback.cues == [.correct])
    }

    @Test func finishedSortGameIsRecordedOnce() throws {
        let model = model()
        let game = SortGameModel(categories: topics, tapGuard: .zero)
        let feedback = GamesSilentFeedback()
        game.deal(model)
        while let entry = game.round?.current {
            game.choose(entry.category, model: model, feedback: feedback)
        }
        game.advance(model: model, feedback: feedback)

        #expect(game.round?.isFinished == true)
        #expect(model.settings.blossoms == 3)
        #expect(feedback.cues.filter { $0 == .finish }.count == 1)
    }

    // MARK: - Stories (R31.9)

    private func story(_ id: String) -> Story {
        Story(id: id, title: ["de": id], lines: content.allItems.prefix(6).map {
            Story.Line(ko: [.init($0.korean, item: $0.id), .init("에 가요.")], translation: ["de": "x"])
        })
    }

    @Test func aStoryIsRecordedOnceAndTheNextOneIsNew() throws {
        let model = model()
        let game = ClozeGameModel(stories: [story("a"), story("b")])
        let feedback = GamesSilentFeedback()
        game.deal(model)
        let first = try #require(game.story)
        #expect(game.round == nil, "no single sentences when a story fits")

        game.check(model: model, feedback: feedback)
        #expect(model.settings.blossoms == 0, "nothing counts while gaps are empty")
        for gap in first.gaps { game.place(gap.answer) }
        #expect(game.progress == 1)
        game.check(model: model, feedback: feedback)
        game.check(model: model, feedback: feedback)
        game.finishStory(feedback: feedback)
        game.finishStory(feedback: feedback)
        #expect(model.settings.blossoms == 3)
        #expect(model.settings.playedStories == [first.storyID])
        #expect(feedback.cues == [.correct, .finish])
        #expect(game.showsStorySummary)

        game.deal(model)
        #expect(!game.showsStorySummary)
        #expect(game.story.map { $0.storyID != first.storyID } == true)
        model.resetProgress()
        #expect(model.settings.playedStories.isEmpty)
    }

    @Test func withoutAStoryThereAreSingleSentences() {
        let game = ClozeGameModel(stories: [])
        game.deal(model())
        #expect(game.story == nil)
        #expect(game.isDealt)
    }
}
