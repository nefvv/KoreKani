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
}
