import KoreanCore
import Observation

/// The state of one visit to the letter game: the puzzle, its end and the next round.
@Observable @MainActor
final class JamoGameModel {
    private(set) var puzzle: JamoPuzzle?
    private(set) var hasStarted = false
    private(set) var showsSummary = false
    private(set) var mood = MascotMood.idle
    private var played: Set<String> = []

    var progress: Double {
        guard let puzzle else { return 0 }
        return puzzle.isOver ? 1 : Double(puzzle.guesses.count) / Double(JamoPuzzle.maxTries)
    }

    /// A new round from a new deal, without the words already played if possible.
    func start(_ model: AppModel) {
        puzzle = JamoPuzzle.make(from: model.makeGameDeal(), excluding: played)
        if let id = puzzle?.item.id { played.insert(id) }
        hasStarted = true
        showsSummary = false
        mood = .idle
    }

    func type(_ letter: Character, feedback: any FeedbackPlaying) {
        guard let puzzle, !puzzle.isOver, !puzzle.isRowFull else { return }
        self.puzzle?.type(letter)
        mood = .idle
        feedback.play(.tap)
    }

    func delete(feedback: any FeedbackPlaying) {
        guard let puzzle, !puzzle.isOver, !puzzle.typed.isEmpty else { return }
        self.puzzle?.delete()
        feedback.play(.tap)
    }

    func useHint() {
        puzzle?.useHint()
    }

    /// The last row of a game records it (once: a finished puzzle accepts no further rows).
    func submit(_ model: AppModel, feedback: any FeedbackPlaying) {
        guard puzzle?.submit() != nil, let puzzle else { return }
        mood = puzzle.isSolved ? .happy : .oops
        feedback.play(puzzle.isSolved ? .correct : .wrong)
        if puzzle.isOver { model.recordGameFinished(blossoms: puzzle.blossoms) }
    }

    func showSummary(feedback: any FeedbackPlaying) {
        guard puzzle?.isOver == true, !showsSummary else { return }
        showsSummary = true
        feedback.play(.finish)
    }
}
