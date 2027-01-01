import Foundation

/// The spaced-repetition rules of design §3. Pure functions; time is always passed in.
public enum SRSEngine {
    /// What a determined result does to an item.
    public struct Outcome: Sendable, Equatable {
        public let newStage: Int
        /// `nil` when `newStage` is 9.
        public let nextReviewAt: Date?
        /// Set when `newStage` is 9.
        public let burnedAt: Date?

        public init(newStage: Int, nextReviewAt: Date?, burnedAt: Date?) {
            self.newStage = newStage
            self.nextReviewAt = nextReviewAt
            self.burnedAt = burnedAt
        }
    }

    /// Rounds down to the full hour: the Unix time rounded down to a multiple of 3600 s.
    /// Needs no calendar. Works for dates before 1970 as well (always rounds towards the past).
    public static func floorToHour(_ date: Date) -> Date {
        Date(timeIntervalSince1970: (date.timeIntervalSince1970 / 3600).rounded(.down) * 3600)
    }

    /// Interval until the next review for an item that arrives at `stage`. `nil` for 0 and 9.
    public static func interval(forStage stage: Int) -> TimeInterval? {
        Stage(rawValue: stage)?.interval
    }

    /// `floorToHour(answeredAt) + interval(stage)`. `nil` for stages without reviews (0 and 9).
    public static func nextReviewDate(forStage stage: Int, answeredAt: Date) -> Date? {
        interval(forStage: stage).map { floorToHour(answeredAt).addingTimeInterval($0) }
    }

    /// Stage change after a determined review result (design §3):
    ///
    ///     if incorrectAnswers == 0: min(9, stage + 1)
    ///     else: penalty = stage >= 5 ? 2 : 1; steps = ceil(incorrectAnswers / 2)
    ///           max(1, stage - steps * penalty)
    ///
    /// `stage` must be 1…8 (an item in review).
    public static func newStage(stage: Int, incorrectAnswers: Int) -> Int {
        guard incorrectAnswers > 0 else { return min(9, stage + 1) }
        let penalty = stage >= 5 ? 2 : 1
        let steps = (incorrectAnswers + 1) / 2
        return max(1, stage - steps * penalty)
    }

    /// The stage change plus the schedule that follows from it.
    public static func apply(stage: Int, incorrectAnswers: Int, answeredAt: Date) -> Outcome {
        let stage = newStage(stage: stage, incorrectAnswers: incorrectAnswers)
        if stage == 9 {
            return Outcome(newStage: 9, nextReviewAt: nil, burnedAt: answeredAt)
        }
        return Outcome(
            newStage: stage,
            nextReviewAt: nextReviewDate(forStage: stage, answeredAt: answeredAt),
            burnedAt: nil
        )
    }

    /// A determined review result applied to a state (R5.8): stage, `nextReviewAt`, `burnedAt`,
    /// and the result statistics – `correctResults += 1` when there was no wrong answer,
    /// otherwise `incorrectResults += 1` (R7.3 counts results, not single answers).
    /// A state that is not in review (stage 0 or 9) is returned unchanged.
    public static func applyReview(to state: ItemState, incorrectAnswers: Int, at answeredAt: Date) -> ItemState {
        guard state.isInReview else { return state }
        let outcome = apply(stage: state.stage, incorrectAnswers: incorrectAnswers, answeredAt: answeredAt)
        var result = state
        result.stage = outcome.newStage
        result.nextReviewAt = outcome.nextReviewAt
        result.burnedAt = outcome.burnedAt
        if incorrectAnswers == 0 {
            result.correctResults += 1
        } else {
            result.incorrectResults += 1
        }
        return result
    }

    /// A passed lesson quiz (R4.6): stage 0 → 1, `startedAt = at`, next review in 4 h after the
    /// full hour. Statistics are untouched (R4.8). A state that is not at stage 0 is returned unchanged.
    public static func passLesson(_ state: ItemState, at date: Date) -> ItemState {
        guard state.isLessonReady else { return state }
        var result = state
        result.stage = 1
        result.startedAt = date
        result.nextReviewAt = nextReviewDate(forStage: 1, answeredAt: date)
        return result
    }

    /// Marking a word as known (R13.5, design §11): from any stage below 9 to stage 9 with no
    /// next review and `burnedAt = at`. `startedAt`, statistics, synonyms and note are kept.
    /// Returns `nil` when the item is already harvested.
    public static func markKnown(_ state: ItemState, at date: Date) -> ItemState? {
        guard !state.isHarvested else { return nil }
        var result = state
        result.stage = 9
        result.nextReviewAt = nil
        result.burnedAt = date
        return result
    }

    /// "Kenne ich etwas" on a lesson card (R4.9): a new word starts at stage 5 ("Pflanze I") instead of 1,
    /// so its first question comes after a week. No lesson was passed, so `startedAt` stays empty.
    /// Returns `nil` at any stage but 0.
    public static func markFamiliar(_ state: ItemState, at date: Date) -> ItemState? {
        guard state.isLessonReady else { return nil }
        var result = state
        result.stage = Stage.plant1.rawValue
        result.nextReviewAt = nextReviewDate(forStage: Stage.plant1.rawValue, answeredAt: date)
        return result
    }

    /// Relearning a harvested item (R7.5, design §3): allowed only at stage 9. Sets stage 1,
    /// `nextReviewAt = floorToHour(at) + 4 h`, `burnedAt = nil`; statistics, synonyms and note
    /// are kept. Returns `nil` at any other stage.
    public static func relearn(_ state: ItemState, at date: Date) -> ItemState? {
        guard state.isHarvested else { return nil }
        var result = state
        result.stage = 1
        result.nextReviewAt = nextReviewDate(forStage: 1, answeredAt: date)
        result.burnedAt = nil
        return result
    }
}
