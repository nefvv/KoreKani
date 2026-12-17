import Foundation
import SwiftData

/// The second version of the stored model (R21, design §15): `ReviewLog` gets `isReview`, so the
/// day's review count of the Lern-Sperre can tell real answers from skips ("Kenne ich",
/// placement) and relearns, which write logs too.
///
/// The change is one new optional property (nil for every existing row): CloudKit-compatible and
/// a lightweight migration (`KoreKaniMigrationPlan`). The other two models are unchanged copies
/// of V1. `SchemaV1` must stay exactly as shipped, or existing stores no longer match a version.
enum SchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)

    static var models: [any PersistentModel.Type] {
        [ItemProgress.self, LevelProgress.self, ReviewLog.self]
    }

    /// Unchanged from `SchemaV1`.
    @Model final class ItemProgress {
        var itemID: String = ""
        var stage: Int = 0
        var unlockedAt: Date = Date.distantPast
        /// When the lesson was passed.
        var startedAt: Date?
        var nextReviewAt: Date?
        var burnedAt: Date?
        var correctResults: Int = 0
        var incorrectResults: Int = 0
        var userSynonyms: [String] = []
        var userNote: String = ""
        /// Set by every mutation; decides between duplicates of equal stage.
        var updatedAt: Date = Date.distantPast

        init() {}
    }

    /// Unchanged from `SchemaV1`.
    @Model final class LevelProgress {
        var level: Int = 0
        var unlockedAt: Date = Date.distantPast
        var levelUpShown: Bool = false
        /// "Alle Level freigeschaltet" was shown for this (last) level.
        var completionShown: Bool = false

        init() {}
    }

    /// One stage change: a determined review result, a skip ("Kenne ich") or a relearn (9 → 1).
    @Model final class ReviewLog {
        var itemID: String = ""
        var reviewedAt: Date = Date.distantPast
        var fromStage: Int = 0
        var toStage: Int = 0
        var incorrectAnswers: Int = 0
        /// `true` for a log written by a real review answer (`ProgressStore.save`). `nil` for
        /// logs of V1 (unknown) and for skips and relearns: only `true` counts for the Lern-Sperre.
        var isReview: Bool?

        init() {}
    }
}

typealias ItemProgress = SchemaV2.ItemProgress
typealias LevelProgress = SchemaV2.LevelProgress
typealias ReviewLog = SchemaV2.ReviewLog
