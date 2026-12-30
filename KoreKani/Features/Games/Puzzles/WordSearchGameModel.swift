import KoreanCore
import Observation

/// The state of one visit to "Wortsalat": the puzzle, the selection, its end and the next round.
@Observable @MainActor
final class WordSearchGameModel {
    typealias Cell = WordSearchPuzzle.Cell

    private(set) var puzzle: WordSearchPuzzle?
    private(set) var hasStarted = false
    private(set) var showsSummary = false
    private(set) var mood = MascotMood.idle
    /// The first syllable of a selection made with two taps.
    private(set) var selected: Cell?
    private var played: Set<String> = []

    var progress: Double {
        guard let puzzle else { return 0 }
        return puzzle.isComplete ? 1 : Double(puzzle.found.count) / Double(puzzle.entries.count)
    }

    /// A new round from a new deal, without the words just played if possible.
    func start(_ model: AppModel) {
        var deal = model.makeGameDeal()
        puzzle = WordSearchPuzzle.make(from: &deal, excluding: played)
        played = Set(puzzle?.entries.map(\.item.id) ?? [])
        hasStarted = true
        showsSummary = false
        selected = nil
        mood = .idle
    }

    /// A finger is on the grid: Kani waits again, so the next word found makes a new hop.
    func touch() {
        mood = .idle
    }

    /// First tap marks the start, the second one the end; a cell in no line with the start moves the start.
    func tap(_ cell: Cell, model: AppModel, feedback: any FeedbackPlaying) {
        guard let puzzle, !puzzle.isComplete else { return }
        if let first = selected, first.row == cell.row || first.column == cell.column {
            if first == cell {
                selected = nil
                feedback.play(.tap)
            } else {
                select(first, cell, model: model, feedback: feedback)
            }
        } else {
            selected = cell
            feedback.play(.tap)
        }
    }

    /// A selection from one cell to another. Returns the found entry's index.
    @discardableResult
    func select(_ first: Cell, _ last: Cell, model: AppModel, feedback: any FeedbackPlaying) -> Int? {
        selected = nil
        guard let puzzle, !puzzle.isComplete else { return nil }
        if let known = puzzle.entry(between: first, and: last), puzzle.found.contains(known) {
            // Found before: not a mistake.
            feedback.play(.tap)
            return nil
        }
        let index = self.puzzle?.select(first, last)
        mood = index == nil ? .oops : .happy
        feedback.play(index == nil ? .wrong : .correct)
        recordIfComplete(model)
        return index
    }

    func hint() {
        puzzle?.hint()
    }

    func reveal(_ model: AppModel) {
        guard let puzzle, !puzzle.isComplete else { return }
        self.puzzle?.reveal()
        selected = nil
        mood = .idle
        recordIfComplete(model)
    }

    func showSummary(feedback: any FeedbackPlaying) {
        guard puzzle?.isComplete == true, !showsSummary else { return }
        showsSummary = true
        feedback.play(.finish)
    }

    /// Called only right after the puzzle became complete, so once per game.
    private func recordIfComplete(_ model: AppModel) {
        // "Auflösen" before the first word is found is not a finished game.
        if let puzzle, puzzle.isComplete, puzzle.blossoms > 0 { model.recordGameFinished(blossoms: puzzle.blossoms) }
    }
}
