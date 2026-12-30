import Foundation

/// The learner's whole progress as one JSON file (R27, design §20): words with own synonyms and
/// notes, levels, every review log, and the few days the streak needs. Settings are not in it.
///
/// Dates are encoded as plain numbers (`Date`'s own Codable form), so they come back exactly.
/// New fields must be optional; anything an older app would misread needs a new `currentFormat`.
struct ProgressBackup: Codable, Equatable, Sendable {
    static let currentFormat = 1

    struct Item: Codable, Equatable, Sendable {
        var itemID: String
        var stage: Int
        var unlockedAt: Date
        var startedAt: Date?
        var nextReviewAt: Date?
        var burnedAt: Date?
        var correctResults: Int
        var incorrectResults: Int
        var userSynonyms: [String]
        var userNote: String
        var updatedAt: Date
    }

    struct Level: Codable, Equatable, Sendable {
        var level: Int
        var unlockedAt: Date
        var levelUpShown: Bool
        var completionShown: Bool
    }

    struct Log: Codable, Equatable, Sendable {
        var itemID: String
        var reviewedAt: Date
        var fromStage: Int
        var toStage: Int
        var incorrectAnswers: Int
        var isReview: Bool?
    }

    /// What the store holds.
    struct Rows: Codable, Equatable, Sendable {
        var items: [Item]
        var levels: [Level]
        var logs: [Log]
    }

    var format = Self.currentFormat
    var createdAt: Date
    var appVersion: String
    var contentVersion: String
    var rows: Rows
    var practiceDays: [Date]
    var vacationPeriods: [DateInterval]
    /// Set when the backup was made during a vacation: it goes on after loading.
    var vacationStart: Date?
    /// "Blüten" of the games (R31.5); missing in backups from before the games.
    var blossoms: Int?

    /// Words whose lesson was passed, for the question before loading.
    var learnedCount: Int { rows.items.filter { $0.stage > 0 }.count }

    // MARK: - File

    enum ReadError: Error, Equatable {
        /// Not a backup of this app, or damaged.
        case unreadable
        /// Written by a newer version of the app.
        case newerFormat
    }

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(self)
    }

    /// Reads and checks a file completely before anything is replaced.
    static func decoded(from data: Data) throws(ReadError) -> ProgressBackup {
        struct Header: Decodable { var format: Int }
        let decoder = JSONDecoder()
        guard let header = try? decoder.decode(Header.self, from: data) else { throw .unreadable }
        guard header.format <= currentFormat else { throw .newerFormat }
        guard let backup = try? decoder.decode(ProgressBackup.self, from: data), backup.isPlausible else { throw .unreadable }
        return backup
    }

    private var isPlausible: Bool {
        let stages = 0...9
        return !rows.items.isEmpty && !rows.levels.isEmpty
            && rows.items.allSatisfy { stages.contains($0.stage) && $0.correctResults >= 0 && $0.incorrectResults >= 0 }
            && rows.logs.allSatisfy { stages.contains($0.fromStage) && stages.contains($0.toStage) }
    }
}

// MARK: - Rows

extension ProgressBackup.Item {
    init(_ row: ItemProgress) {
        self.init(
            itemID: row.itemID, stage: row.stage, unlockedAt: row.unlockedAt, startedAt: row.startedAt,
            nextReviewAt: row.nextReviewAt, burnedAt: row.burnedAt, correctResults: row.correctResults,
            incorrectResults: row.incorrectResults, userSynonyms: row.userSynonyms, userNote: row.userNote,
            updatedAt: row.updatedAt
        )
    }

    var row: ItemProgress {
        let row = ItemProgress()
        row.itemID = itemID
        row.stage = stage
        row.unlockedAt = unlockedAt
        row.startedAt = startedAt
        row.nextReviewAt = nextReviewAt
        row.burnedAt = burnedAt
        row.correctResults = correctResults
        row.incorrectResults = incorrectResults
        row.userSynonyms = userSynonyms
        row.userNote = userNote
        row.updatedAt = updatedAt
        return row
    }
}

extension ProgressBackup.Level {
    init(_ row: LevelProgress) {
        self.init(level: row.level, unlockedAt: row.unlockedAt, levelUpShown: row.levelUpShown, completionShown: row.completionShown)
    }

    var row: LevelProgress {
        let row = LevelProgress()
        row.level = level
        row.unlockedAt = unlockedAt
        row.levelUpShown = levelUpShown
        row.completionShown = completionShown
        return row
    }
}

extension ProgressBackup.Log {
    init(_ row: ReviewLog) {
        self.init(
            itemID: row.itemID, reviewedAt: row.reviewedAt, fromStage: row.fromStage, toStage: row.toStage,
            incorrectAnswers: row.incorrectAnswers, isReview: row.isReview
        )
    }

    var row: ReviewLog {
        let row = ReviewLog()
        row.itemID = itemID
        row.reviewedAt = reviewedAt
        row.fromStage = fromStage
        row.toStage = toStage
        row.incorrectAnswers = incorrectAnswers
        row.isReview = isReview
        return row
    }
}
