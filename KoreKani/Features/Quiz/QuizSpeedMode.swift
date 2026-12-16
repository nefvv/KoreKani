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

/// The speed-mode decision (R18, design §13) as a pure function, so it is unit-testable.
enum QuizSpeedMode {
    /// The notice to show when a question continues at once, nil when it does not (the normal
    /// feedback appears). It continues only when speed mode is on and the answer was judged
    /// plainly correct right now: not wrong, not a typo, and not "Als richtig werten", which
    /// turns an earlier `.wrong` into `.correct` (`previous` is then not nil).
    static func notice(
        enabled: Bool,
        previous: AnswerOutcome?,
        outcome: AnswerOutcome?,
        stageChange: StageChange?,
        showsStage: Bool
    ) -> QuizSpeedNotice? {
        guard enabled, previous == nil, outcome == .correct else { return nil }
        return QuizSpeedNotice(stageChange: stageChange, showsStage: showsStage)
    }

    /// How long the notice stays (R18.2).
    static let noticeDuration: Duration = .milliseconds(1500)
}
