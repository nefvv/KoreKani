import Foundation
import KoreanCore

/// The learner's stored progress (design §4). The store is created for one `Content` and
/// reads every threshold, level and item through it, so a content update is simply a store
/// built with the new content.
///
/// Every mutation stamps `updatedAt` on the rows it touches and saves immediately (R11.4).
/// All dates come from the caller, which reads them from the injected clock (R12.2).
@MainActor protocol ProgressStoring: AnyObject {
    /// Launch reconciliation (R3.2, R3.7), idempotent: dedupe rows, unlock level 1 when no level
    /// is unlocked, give every item of an unlocked level a row (stage 0), run the level unlock.
    func reconcile(at date: Date)

    /// One state per stored item that exists in the content. Orphaned rows are ignored, never
    /// deleted. In content order.
    func allStates() -> [ItemState]

    /// Unlocked levels that exist in the content, ascending.
    func unlockedLevels() -> [Int]

    /// The lowest unlocked level whose level-up sheet has not been shown yet.
    func pendingLevelUp() -> Int?

    /// The last level of the content when it is unlocked, its threshold is met and the
    /// "Alle Level freigeschaltet" message has not been shown for it yet (R3.5).
    func pendingCompletion() -> Int?

    /// A determined review result (R5.8): applies the SRS rules to the stored stage, writes a
    /// `ReviewLog`, then unlocks every level whose predecessor reached its threshold (R3.3).
    /// Ignored when the item has no row or is not in review (stage 0 or 9).
    func save(result: ItemResult, at date: Date)

    /// A passed lesson quiz item: stage 0 → 1, next review 4 h after the full hour (R4.6).
    /// Ignored unless the item is at stage 0.
    func passLesson(itemID: String, at date: Date)

    /// "Wieder lernen" (R7.5): stage 9 → 1 with a `ReviewLog` 9 → 1.
    /// Returns false and changes nothing at any other stage.
    @discardableResult
    func relearn(itemID: String, at date: Date) -> Bool

    /// Marks unlocked items as known (R13.4, R13.5): stage 9 with a `ReviewLog` to 9, then the
    /// level unlock runs. Items without a row (locked) or already at stage 9 are skipped.
    func markKnown(itemIDs: [String], at date: Date)

    /// "Kenne ich etwas" (R4.9): stage 0 → 5 with a `ReviewLog`, then the level unlock runs.
    /// Ignored unless the item is at stage 0.
    func markFamiliar(itemID: String, at date: Date)

    /// Skips levels 1…`level` (R13.3, R14.5, design §11): unlocks each without a level-up
    /// sheet, marks all its items known, then runs the level unlock, which opens the next
    /// level with a normal sheet.
    func markLevelsKnown(through level: Int, at date: Date)

    /// Creates the level's row (level 1 with `levelUpShown = true`) and a stage-0 row for each
    /// of its items that has none yet. Does nothing for a level missing from the content.
    func unlock(level: Int, at date: Date)

    func markLevelUpShown(level: Int)
    func markCompletionShown(level: Int)

    /// Replaces the item's own synonyms (R7.3, R7.4). Ignored when the item has no row.
    func updateSynonyms(itemID: String, _ synonyms: [String], at date: Date)

    /// Replaces the item's own note (R7.3). Ignored when the item has no row.
    func updateNote(itemID: String, _ note: String, at date: Date)

    /// Ends vacation mode (R17.3): adds `interval` to every non-nil `nextReviewAt` and stamps
    /// those rows' `updatedAt` with `date` (like every other write, for the dedupe of design §4).
    /// One fetch, one save, no `ReviewLog`; stages and counts stay as they are.
    func shiftReviews(by interval: TimeInterval, at date: Date)

    /// What the learner did since `dayStart` (R21.3, design §15), one count query each: reviews
    /// answered (`ReviewLog.isReview`; skips, placement and relearns never count) and lessons
    /// passed (`ItemProgress.startedAt`; a skipped word has none). Practice saves nothing.
    func learningDayCounts(since dayStart: Date) -> LearningDayCounts

    /// Every stored stage change (R24.3), in no particular order.
    func historyLogs() -> [ProgressHistory.LogEntry]

    /// When each passed lesson happened (`ItemProgress.startedAt`).
    func lessonDates() -> [Date]

    /// Everything stored, for a backup (R27). Throws instead of returning a part: a backup with
    /// missing rows would look complete.
    func backupRows() throws -> ProgressBackup.Rows

    /// Replaces everything stored with `rows` in one save (R27.3). When it throws, the progress is
    /// as it was. Call `reconcile(at:)` afterwards.
    func replaceAll(with rows: ProgressBackup.Rows) throws

    /// "Fortschritt zurücksetzen" (R8.2): deletes every row, then reconciles again, which
    /// returns to the first-launch state.
    func resetAll(at date: Date)

    #if DEBUG
    /// "Alle fälligen jetzt" (R12.1): every item in stages 1–8 gets `nextReviewAt = date`.
    func makeAllDue(at date: Date)

    /// "Nächstes Level freischalten" (R12.1): unlocks the level after the highest unlocked one.
    /// Returns false when there is none.
    @discardableResult
    func unlockNextLevel(at date: Date) -> Bool
    #endif
}

extension ProgressStoring {
    /// The instants that make their day active (R23.1): review answers and passed lessons.
    func activeDates() -> [Date] {
        historyLogs().filter(\.countsAsReview).map(\.date) + lessonDates()
    }
}

/// The day's progress for the Lern-Sperre (`ProgressStoring.learningDayCounts(since:)`).
struct LearningDayCounts: Equatable, Sendable {
    var reviews = 0
    var lessons = 0
}
