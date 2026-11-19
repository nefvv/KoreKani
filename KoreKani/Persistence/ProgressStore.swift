import Foundation
import KoreanCore
import os
import SwiftData

/// `ProgressStoring` on SwiftData (design §4).
///
/// Uniqueness of `itemID` and `level` is kept here, not by the schema (CloudKit rules): rows are
/// fetched before they are created, and `reconcile` removes duplicates that sync could bring in,
/// keeping the row with the higher stage, then the later `updatedAt`.
@MainActor final class ProgressStore: ProgressStoring {
    let container: ModelContainer
    let context: ModelContext
    let content: Content

    private static let logger = Logger(subsystem: "KoreKani", category: "ProgressStore")

    init(container: ModelContainer, content: Content) {
        self.container = container
        context = container.mainContext
        self.content = content
    }

    /// The container for the app (`inMemory: false`) or for tests and previews. Always built
    /// from the versioned schema and the migration plan. CloudKit stays off until sync (L1).
    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV1.self)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, migrationPlan: KoreKaniMigrationPlan.self, configurations: [configuration])
    }

    // MARK: - Reading

    func allStates() -> [ItemState] {
        let states = bestItemRows().values.map(\.state).filter { content.contains(itemID: $0.itemID) }
        return states.sorted {
            guard let a = content.position(ofItem: $0.itemID), let b = content.position(ofItem: $1.itemID) else { return false }
            return a < b
        }
    }

    func unlockedLevels() -> [Int] {
        Set(levelRows().map(\.level)).filter { content.level(number: $0) != nil }.sorted()
    }

    func pendingLevelUp() -> Int? {
        let shown = Set(levelRows().filter(\.levelUpShown).map(\.level))
        return unlockedLevels().first { !shown.contains($0) }
    }

    func pendingCompletion() -> Int? {
        guard let last = content.lastLevelNumber else { return nil }
        let rows = levelRows().filter { $0.level == last }
        guard !rows.isEmpty, !rows.contains(where: \.completionShown),
              let info = LevelUnlocker.progress(level: last, states: allStates(), content: content),
              info.isThresholdMet
        else { return nil }
        return last
    }

    // MARK: - Launch reconciliation

    func reconcile(at date: Date) {
        dedupe()
        if levelRows().isEmpty {
            unlock(level: 1, at: date)
        }
        for level in unlockedLevels() {
            createMissingItemRows(level: level, at: date)
        }
        runLevelUnlocker(at: date)
        persist()
    }

    /// Step 1 of the reconciliation. Items: higher stage wins, then the later `updatedAt`.
    /// Levels carry no stage: the duplicates are merged into one row (earliest unlock, a sheet
    /// counts as shown when any copy shows it).
    private func dedupe() {
        for rows in Dictionary(grouping: fetch(ItemProgress.self), by: \.itemID).values where rows.count > 1 {
            let keep = Self.best(of: rows)
            for row in rows where row !== keep {
                context.delete(row)
            }
        }
        for rows in Dictionary(grouping: levelRows(), by: \.level).values where rows.count > 1 {
            let keep = rows[0]
            keep.unlockedAt = rows.map(\.unlockedAt).min() ?? keep.unlockedAt
            keep.levelUpShown = rows.contains(where: \.levelUpShown)
            keep.completionShown = rows.contains(where: \.completionShown)
            for row in rows.dropFirst() {
                context.delete(row)
            }
        }
        persist()
    }

    // MARK: - Mutations

    func save(result: ItemResult, at date: Date) {
        guard let row = itemRow(result.itemID), row.state.isInReview else { return }
        let before = row.stage
        row.apply(SRSEngine.applyReview(to: row.state, incorrectAnswers: result.incorrectAnswers, at: date), at: date)
        insertLog(itemID: result.itemID, from: before, to: row.stage, incorrectAnswers: result.incorrectAnswers, at: date)
        runLevelUnlocker(at: date)
        persist()
    }

    func passLesson(itemID: String, at date: Date) {
        guard let row = itemRow(itemID), row.state.isLessonReady else { return }
        row.apply(SRSEngine.passLesson(row.state, at: date), at: date)
        persist()
    }

    @discardableResult
    func relearn(itemID: String, at date: Date) -> Bool {
        guard let row = itemRow(itemID), let relearned = SRSEngine.relearn(row.state, at: date) else { return false }
        let before = row.stage
        row.apply(relearned, at: date)
        insertLog(itemID: itemID, from: before, to: relearned.stage, incorrectAnswers: 0, at: date)
        persist()
        return true
    }

    func markKnown(itemIDs: [String], at date: Date) {
        markKnownRows(itemIDs: itemIDs, at: date)
        runLevelUnlocker(at: date)
        persist()
    }

    func markLevelsKnown(through level: Int, at date: Date) {
        let skipped = content.levels.filter { $0.level <= level }
        guard !skipped.isEmpty else { return }
        for levelModel in skipped {
            unlock(level: levelModel.level, at: date)
            for row in levelRows() where row.level == levelModel.level {
                row.levelUpShown = true
            }
            markKnownRows(itemIDs: levelModel.items.map(\.id), at: date)
        }
        runLevelUnlocker(at: date)
        persist()
    }

    func unlock(level: Int, at date: Date) {
        guard content.level(number: level) != nil else { return }
        if levelRows().allSatisfy({ $0.level != level }) {
            let row = LevelProgress()
            row.level = level
            row.unlockedAt = date
            // Level 1 is the start, not an achievement: no level-up sheet for it.
            row.levelUpShown = level == 1
            context.insert(row)
        }
        createMissingItemRows(level: level, at: date)
        persist()
    }

    func markLevelUpShown(level: Int) {
        for row in levelRows() where row.level == level {
            row.levelUpShown = true
        }
        persist()
    }

    func markCompletionShown(level: Int) {
        for row in levelRows() where row.level == level {
            row.completionShown = true
        }
        persist()
    }

    func updateSynonyms(itemID: String, _ synonyms: [String], at date: Date) {
        guard let row = itemRow(itemID) else { return }
        row.userSynonyms = synonyms
        row.updatedAt = date
        persist()
    }

    func updateNote(itemID: String, _ note: String, at date: Date) {
        guard let row = itemRow(itemID) else { return }
        row.userNote = note
        row.updatedAt = date
        persist()
    }

    func resetAll(at date: Date) {
        for row in fetch(ItemProgress.self) { context.delete(row) }
        for row in fetch(LevelProgress.self) { context.delete(row) }
        for row in fetch(ReviewLog.self) { context.delete(row) }
        persist()
        reconcile(at: date)
    }

    #if DEBUG
    func makeAllDue(at date: Date) {
        for row in bestItemRows().values where row.state.isInReview {
            row.nextReviewAt = date
            row.updatedAt = date
        }
        persist()
    }

    @discardableResult
    func unlockNextLevel(at date: Date) -> Bool {
        let highest = unlockedLevels().last ?? 0
        guard let next = content.levelNumbers.first(where: { $0 > highest }) else { return false }
        unlock(level: next, at: date)
        return true
    }

    /// Writes the given states as they are, creating rows where needed. Previews and tests use
    /// it to set up a scenario; the app never does.
    func overwrite(_ states: [ItemState], at date: Date) {
        for state in states {
            let row = itemRow(state.itemID) ?? insertItemRow(itemID: state.itemID)
            row.apply(state, at: date)
        }
        persist()
    }
    #endif

    // MARK: - Helpers

    private func runLevelUnlocker(at date: Date) {
        let evaluation = LevelUnlocker.evaluate(unlockedLevels: Set(unlockedLevels()), states: allStates(), content: content)
        for level in evaluation.levelsToUnlock {
            unlock(level: level, at: date)
        }
    }

    private func markKnownRows(itemIDs: [String], at date: Date) {
        for itemID in itemIDs {
            guard let row = itemRow(itemID), let known = SRSEngine.markKnown(row.state, at: date) else { continue }
            let before = row.stage
            row.apply(known, at: date)
            insertLog(itemID: itemID, from: before, to: 9, incorrectAnswers: 0, at: date)
        }
    }

    private func createMissingItemRows(level: Int, at date: Date) {
        guard let levelModel = content.level(number: level) else { return }
        let existing = Set(fetch(ItemProgress.self).map(\.itemID))
        for item in levelModel.items where !existing.contains(item.id) {
            let row = insertItemRow(itemID: item.id)
            row.unlockedAt = date
            row.updatedAt = date
        }
    }

    private func insertItemRow(itemID: String) -> ItemProgress {
        let row = ItemProgress()
        row.itemID = itemID
        context.insert(row)
        return row
    }

    private func insertLog(itemID: String, from: Int, to: Int, incorrectAnswers: Int, at date: Date) {
        let log = ReviewLog()
        log.itemID = itemID
        log.reviewedAt = date
        log.fromStage = from
        log.toStage = to
        log.incorrectAnswers = incorrectAnswers
        context.insert(log)
    }

    /// The row of an item; with duplicates (before the launch dedupe) the one that would be kept.
    private func itemRow(_ itemID: String) -> ItemProgress? {
        let descriptor = FetchDescriptor<ItemProgress>(predicate: #Predicate { $0.itemID == itemID })
        let rows = (try? context.fetch(descriptor)) ?? []
        return rows.isEmpty ? nil : Self.best(of: rows)
    }

    private func bestItemRows() -> [String: ItemProgress] {
        Dictionary(grouping: fetch(ItemProgress.self), by: \.itemID).mapValues(Self.best(of:))
    }

    private func levelRows() -> [LevelProgress] {
        fetch(LevelProgress.self)
    }

    private static func best(of rows: [ItemProgress]) -> ItemProgress {
        rows.max { ($0.stage, $0.updatedAt) < ($1.stage, $1.updatedAt) } ?? rows[0]
    }

    private func fetch<T: PersistentModel>(_ type: T.Type) -> [T] {
        do {
            return try context.fetch(FetchDescriptor<T>())
        } catch {
            Self.logger.error("Fetch failed: \(String(describing: error), privacy: .public)")
            return []
        }
    }

    private func persist() {
        do {
            try context.save()
        } catch {
            Self.logger.error("Save failed: \(String(describing: error), privacy: .public)")
        }
    }
}
