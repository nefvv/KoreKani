import KoreanCore

/// What the floating notice of speed mode (R18.2) shows.
enum QuizSpeedNotice: Equatable, Sendable {
    /// "Richtig" alone: the stage does not change, or no stage is shown (lesson quiz, practice, placement).
    case plain
    /// "Richtig" with ↑ / ↓ and the new stage.
    case moved(StageChange)

    /// - Parameter showsStage: false in the lesson quiz, where the notice is always plain (R18.2).
    init(stageChange: StageChange?, showsStage: Bool) {
        if showsStage, let stageChange, stageChange.direction != .same {
            self = .moved(stageChange)
        } else {
            self = .plain
        }
    }
}

/// The speed-mode decision (R18, design §13) as pure functions, so it is unit-testable.
enum QuizSpeedMode {
    /// Whether the question goes on at once instead of showing its feedback. Decided by
    /// `QuestionView` when `submit` returns, before the flow's outcome reaches the view, so the
    /// feedback is never inserted for it (its auto-play would speak a Recall answer over the next
    /// question). Only a plainly correct answer with speed mode on: a typo, a wrong answer and a
    /// retry never do, and "Als richtig werten" turns an earlier `.wrong` into `.correct` without a
    /// new `submit`, so it keeps the normal feedback. Toggling ⚡ while a feedback is up changes
    /// nothing for that question.
    static func continuesAtOnce(enabled: Bool, answered: AnswerOutcome) -> Bool {
        enabled && answered == .correct
    }

    /// How long the notice stays (R18.2).
    static let noticeDuration: Duration = .milliseconds(1500)
}
