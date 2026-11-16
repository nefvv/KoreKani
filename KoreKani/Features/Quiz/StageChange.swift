import Foundation
import KoreanCore

/// The stage move of an item that a correct answer completed (owner request, 2026-11-16).
/// Flows set it from the determined result; `FeedbackView` shows it below "Richtig!".
struct StageChange: Equatable, Sendable {
    let from: Int
    let to: Int

    init(from: Int, to: Int) {
        self.from = from
        self.to = to
    }

    init(_ result: ItemResult) {
        self.init(from: result.stageBefore, to: result.stageAfter)
    }

    enum Direction: Equatable, Sendable { case up, down, same }

    var direction: Direction {
        to > from ? .up : (to < from ? .down : .same)
    }

    var stage: Stage { Stage(stageNumber: to) }

    /// Auto-continue delay after a plain correct answer (R5.5); longer when a stage change is
    /// shown, so the new stage can be read (owner request).
    static func autoContinueDelay(for change: StageChange?) -> Duration {
        change == nil ? .milliseconds(600) : .milliseconds(1200)
    }
}
