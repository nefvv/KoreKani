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

    /// Creates the level's row (level 1 with `levelUpShown = true`) and a stage-0 row for each
    /// of its items that has none yet. Does nothing for a level missing from the content.
    func unlock(level: Int, at date: Date)

    func markLevelUpShown(level: Int)
    func markCompletionShown(level: Int)

    /// Replaces the item's own synonyms (R7.3, R7.4). Ignored when the item has no row.
    func updateSynonyms(itemID: String, _ synonyms: [String], at date: Date)

    /// Replaces the item's own note (R7.3). Ignored when the item has no row.
    func updateNote(itemID: String, _ note: String, at date: Date)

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
