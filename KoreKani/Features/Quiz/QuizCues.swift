import KoreanCore

/// Which sound and vibration an answer gets (R29.1), and when speech may follow it (R29.2).
enum QuizCues {
    /// Roughly the length of the right and wrong sounds.
    static let chime: Duration = .milliseconds(400)

    /// The one cue of a judged answer. Retries are not outcomes of the view (they play `.retry`).
    static func cue(for outcome: AnswerOutcome) -> FeedbackCue? {
        switch outcome {
        case .correct, .correctWithTypo: .correct
        case .wrong: .wrong
        case .wrongScript, .otherItem: nil
        }
    }

    /// How long to wait before speaking (or playing the next sound); nil: right away.
    /// - Parameter followsCue: an answer cue has just started.
    static func delay(followsCue: Bool, sounds: Bool) -> Duration? {
        followsCue && sounds ? chime : nil
    }
}

extension MascotMood {
    /// Kani on the progress bar of a quiz (R30.1): waiting, happy or startled.
    init(outcome: AnswerOutcome?) {
        switch outcome {
        case .correct, .correctWithTypo: self = .happy
        case .wrong: self = .oops
        case .wrongScript, .otherItem, nil: self = .idle
        }
    }
}
