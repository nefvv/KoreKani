import Foundation
import SwiftData

/// The first version of the stored model (design §4). Versioned from the first build, so later
/// model changes and the CloudKit switch have a defined starting point.
///
/// CloudKit rules: every property has a default or is optional, no `@Attribute(.unique)`, no
/// relationships. Uniqueness of `itemID` and `level` is enforced by `ProgressStore`
/// (fetch-or-create plus a dedupe pass at launch).
enum SchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [ItemProgress.self, LevelProgress.self, ReviewLog.self]
    }

    /// The learning progress of one item of an unlocked level. Locked items have no row.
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

    /// One unlocked level and its one-time sheets (design §3 "Sheets, each shown once").
    @Model final class LevelProgress {
        var level: Int = 0
        var unlockedAt: Date = Date.distantPast
        var levelUpShown: Bool = false
        /// "Alle Level freigeschaltet" was shown for this (last) level.
        var completionShown: Bool = false

        init() {}
    }

    /// One stage change: a determined review result or a relearn (9 → 1).
    @Model final class ReviewLog {
        var itemID: String = ""
        var reviewedAt: Date = Date.distantPast
        var fromStage: Int = 0
        var toStage: Int = 0
        var incorrectAnswers: Int = 0

        init() {}
    }
}

typealias ItemProgress = SchemaV1.ItemProgress
typealias LevelProgress = SchemaV1.LevelProgress
typealias ReviewLog = SchemaV1.ReviewLog

/// Migrations between schema versions. Only V1 exists so far.
enum KoreKaniMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}
