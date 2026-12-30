import KoreanCore
import Testing
@testable import KoreKani

@MainActor
@Suite struct PuzzlesGameTests {
    private final class Cues: FeedbackPlaying {
        var played: [FeedbackCue] = []
        func play(_ cue: FeedbackCue) { played.append(cue) }
    }

    @Test func jamoRecordsAFinishedGameOnce() throws {
        let model = AppModel.everythingLearned
        let cues = Cues()
        let game = JamoGameModel()
        game.start(model)
        let target = try #require(game.puzzle?.target)
        let before = model.settings.blossoms
        for letter in target { game.type(letter, feedback: cues) }
        game.submit(model, feedback: cues)
        game.submit(model, feedback: cues)
        game.showSummary(feedback: cues)
        game.showSummary(feedback: cues)
        #expect(model.settings.blossoms == before + 3)
        #expect(cues.played.filter { $0 == .finish }.count == 1)

        let first = game.puzzle?.item.id
        game.start(model)
        #expect(game.puzzle?.item.id != first)
        #expect(!game.showsSummary)
    }

    @Test func wordSearchByTwoTapsAndReveal() throws {
        let model = AppModel.everythingLearned
        let cues = Cues()
        let game = WordSearchGameModel()
        game.start(model)
        let entry = try #require(game.puzzle?.entries.first)
        let before = model.settings.blossoms
        game.tap(entry.cells[0], model: model, feedback: cues)
        #expect(game.selected == entry.cells[0])
        game.tap(entry.cells[entry.cells.count - 1], model: model, feedback: cues)
        #expect(game.puzzle?.found == [0])
        #expect(cues.played == [.tap, .correct])
        #expect(model.settings.blossoms == before)
        // The same word again is no mistake.
        game.select(entry.cells[0], entry.cells[entry.cells.count - 1], model: model, feedback: cues)
        #expect(cues.played == [.tap, .correct, .tap])
        game.reveal(model)
        game.reveal(model)
        #expect(model.settings.blossoms == before + 1)
    }
}
