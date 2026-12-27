import Foundation

/// The learning state of one item, as a plain value.
///
/// The app converts between its SwiftData rows and `ItemState` in `ProgressStore`; KoreanCore
/// never sees the persistence layer (design §1). An item of a locked level has no state at all.
public struct ItemState: Sendable, Equatable, Identifiable {
    public var itemID: String
    /// SRS stage 0–9 (design §3). 0 = lesson-ready, 1–8 = in review, 9 = harvested.
    public var stage: Int
    public var unlockedAt: Date
    /// When the lesson was passed.
    public var startedAt: Date?
    /// `nil` at stage 0 and stage 9.
    public var nextReviewAt: Date?
    /// Set when the item reached stage 9.
    public var burnedAt: Date?
    /// Number of review results without a wrong answer (R7.3).
    public var correctResults: Int
    /// Number of review results with at least one wrong answer (R7.3).
    public var incorrectResults: Int
    public var userSynonyms: [String]
    public var userNote: String

    public var id: String { itemID }

    public init(
        itemID: String,
        stage: Int = 0,
        unlockedAt: Date = .distantPast,
        startedAt: Date? = nil,
        nextReviewAt: Date? = nil,
        burnedAt: Date? = nil,
        correctResults: Int = 0,
        incorrectResults: Int = 0,
        userSynonyms: [String] = [],
        userNote: String = ""
    ) {
        self.itemID = itemID
        self.stage = stage
        self.unlockedAt = unlockedAt
        self.startedAt = startedAt
        self.nextReviewAt = nextReviewAt
        self.burnedAt = burnedAt
        self.correctResults = correctResults
        self.incorrectResults = incorrectResults
        self.userSynonyms = userSynonyms
        self.userNote = userNote
    }

    /// Stage 0: waiting for its lesson.
    public var isLessonReady: Bool { stage == 0 }

    /// Stages 1–8: comes back in reviews.
    public var isInReview: Bool { (1...8).contains(stage) }

    /// "Known" means stage ≥ 5 (requirements, Terms). Counts for the level unlock (R3.3).
    public var isKnown: Bool { stage >= Stage.knownThreshold }

    /// Stage 9: no more reviews.
    public var isHarvested: Bool { stage >= 9 }

    /// R26.1: still in review, wrong in at least 2 reviews and in at least a third of all. A word
    /// leaves the list by itself once it is answered right often enough.
    public var isDifficult: Bool {
        isInReview && incorrectResults >= 2 && incorrectResults * 3 >= correctResults + incorrectResults
    }

    /// R5.1: an item is due when its stage is 1–8 and `nextReviewAt ≤ now`.
    public func isDue(at now: Date) -> Bool {
        guard isInReview, let nextReviewAt else { return false }
        return nextReviewAt <= now
    }

    public var stageGroup: StageGroup { Stage(clamping: stage).group }
}
