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

    @Test func finishedSortGameIsRecordedOnce() throws {
        let model = model()
        let topics = Dictionary(uniqueKeysWithValues: (0..<12).map {
            (Fixture.itemID(level: 1, index: $0), $0 < 6 ? WordCategory.animals : .food)
        })
        let game = SortGameModel(categories: WordCategories(categoryOfItem: topics))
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
