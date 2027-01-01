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

    /// `allStates()` until the next write: with thousands of words one saved answer would
    /// otherwise rebuild it several times (level unlock, refresh, completion, reminders).
    /// Writes to single rows patch it (`patchCache`); every other write drops it (`persist()`,
    /// `insertItemRow`).
    private var statesCache: [ItemState]?
    private var cacheIndex: [String: Int] = [:]

    init(container: ModelContainer, content: Content) {
        self.container = container
        context = container.mainContext
        self.content = content
    }

    /// The container for the app (`inMemory: false`) or for tests and previews. Always built
    /// from the latest versioned schema and the migration plan. CloudKit stays off until sync (L1).
    /// `url` is only for the migration tests (a store file of their own); the app uses the default location.
    static func makeContainer(inMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV2.self)
        let configuration = if let url {
            ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        } else {
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
        }
        return try ModelContainer(for: schema, migrationPlan: KoreKaniMigrationPlan.self, configurations: [configuration])
    }

    // MARK: - Reading

    func allStates() -> [ItemState] {
        if let statesCache { return statesCache }
        let states = bestItemRows().values.compactMap { row -> (Content.ItemPosition, ItemState)? in
            content.position(ofItem: row.itemID).map { ($0, row.state) }
        }
        let sorted = states.sorted { $0.0 < $1.0 }.map(\.1)
        statesCache = sorted
        cacheIndex = Dictionary(uniqueKeysWithValues: sorted.enumerated().map { ($1.itemID, $0) })
        return sorted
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
        // One read of the item IDs for all levels: reading them per level made the launch take
        // 1.8 s at level 50 and 6.9 s at level 100 (found with the `level50`/`finished` test profiles).
        var existing = Set(fetch(ItemProgress.self).map(\.itemID))
        for level in unlockedLevels() {
            createMissingItemRows(level: level, existing: &existing, at: date)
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
        patchCache(row)
        insertLog(itemID: result.itemID, from: before, to: row.stage, incorrectAnswers: result.incorrectAnswers, isReview: true, at: date)
        runLevelUnlocker(at: date)
        persist(keepingCache: true)
    }

    func passLesson(itemID: String, at date: Date) {
        guard let row = itemRow(itemID), row.state.isLessonReady else { return }
        row.apply(SRSEngine.passLesson(row.state, at: date), at: date)
        patchCache(row)
        persist(keepingCache: true)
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
        markKnownRows(itemIDs: itemIDs, rows: bestItemRows(), at: date)
        runLevelUnlocker(at: date)
        persist(keepingCache: true)
    }

    func markFamiliar(itemID: String, at date: Date) {
        guard let row = itemRow(itemID), let familiar = SRSEngine.markFamiliar(row.state, at: date) else { return }
        let before = row.stage
        row.apply(familiar, at: date)
        patchCache(row)
        insertLog(itemID: itemID, from: before, to: familiar.stage, incorrectAnswers: 0, at: date)
        runLevelUnlocker(at: date)
        persist(keepingCache: true)
    }

    func markLevelsKnown(through level: Int, at date: Date) {
        let skipped = content.levels.filter { $0.level <= level }
        guard !skipped.isEmpty else { return }
        // One pass over the rows: skipping 90 levels touches thousands of words.
        var rowsByLevel = Dictionary(grouping: levelRows(), by: \.level)
        var itemRows = bestItemRows()
        for levelModel in skipped {
            if rowsByLevel[levelModel.level] == nil {
                let row = LevelProgress()
                row.level = levelModel.level
                row.unlockedAt = date
                context.insert(row)
                rowsByLevel[levelModel.level] = [row]
            }
            for row in rowsByLevel[levelModel.level] ?? [] {
                row.levelUpShown = true
            }
            for item in levelModel.items where itemRows[item.id] == nil {
                let row = insertItemRow(itemID: item.id)
                row.unlockedAt = date
                row.updatedAt = date
                itemRows[item.id] = row
            }
            markKnownRows(itemIDs: levelModel.items.map(\.id), rows: itemRows, at: date)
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

    func shiftReviews(by interval: TimeInterval, at date: Date) {
        for row in fetch(ItemProgress.self) {
            guard let next = row.nextReviewAt else { continue }
            row.nextReviewAt = next.addingTimeInterval(interval)
            row.updatedAt = date
        }
        // `persist()` drops the states cache, so the next `allStates()` reads the shifted dates.
        persist()
    }

    func learningDayCounts(since dayStart: Date) -> LearningDayCounts {
        let reviews = FetchDescriptor<ReviewLog>(
            predicate: #Predicate { $0.isReview == true && $0.reviewedAt >= dayStart }
        )
        let lessons = FetchDescriptor<ItemProgress>(
            predicate: #Predicate { $0.startedAt != nil && $0.startedAt! >= dayStart }
        )
        return LearningDayCounts(reviews: count(reviews), lessons: count(lessons))
    }

    /// Only the four properties the history needs: there is a log for every answer ever given.
    func historyLogs() -> [ProgressHistory.LogEntry] {
        var descriptor = FetchDescriptor<ReviewLog>()
        descriptor.propertiesToFetch = [\.reviewedAt, \.fromStage, \.toStage, \.isReview]
        return fetch(descriptor).map {
            ProgressHistory.LogEntry(date: $0.reviewedAt, fromStage: $0.fromStage, toStage: $0.toStage, isReview: $0.isReview)
        }
    }

    func lessonDates() -> [Date] {
        var descriptor = FetchDescriptor<ItemProgress>(predicate: #Predicate { $0.startedAt != nil })
        descriptor.propertiesToFetch = [\.startedAt]
        return fetch(descriptor).compactMap(\.startedAt)
    }

    func backupRows() throws -> ProgressBackup.Rows {
        ProgressBackup.Rows(
            items: try context.fetch(FetchDescriptor<ItemProgress>(sortBy: [SortDescriptor(\.itemID)])).map(ProgressBackup.Item.init),
            levels: try context.fetch(FetchDescriptor<LevelProgress>(sortBy: [SortDescriptor(\.level)])).map(ProgressBackup.Level.init),
            logs: try context.fetch(FetchDescriptor<ReviewLog>(sortBy: [SortDescriptor(\.reviewedAt), SortDescriptor(\.itemID)])).map(ProgressBackup.Log.init)
        )
    }

    func replaceAll(with rows: ProgressBackup.Rows) throws {
        statesCache = nil
        do {
            for row in try context.fetch(FetchDescriptor<ItemProgress>()) { context.delete(row) }
            for row in try context.fetch(FetchDescriptor<LevelProgress>()) { context.delete(row) }
            for row in try context.fetch(FetchDescriptor<ReviewLog>()) { context.delete(row) }
            for item in rows.items { context.insert(item.row) }
            for level in rows.levels { context.insert(level.row) }
            for log in rows.logs { context.insert(log.row) }
            try context.save()
        } catch {
            Self.logger.error("Loading a backup failed: \(String(describing: error), privacy: .public)")
            context.rollback()
            throw error
        }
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
        // One fetch for all rows: previews overwrite all 5000 words.
        var rows = bestItemRows()
        for state in states {
            let row = rows[state.itemID] ?? insertItemRow(itemID: state.itemID)
            rows[state.itemID] = row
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

    private func markKnownRows(itemIDs: [String], rows: [String: ItemProgress], at date: Date) {
        for itemID in itemIDs {
            guard let row = rows[itemID], let known = SRSEngine.markKnown(row.state, at: date) else { continue }
            let before = row.stage
            row.apply(known, at: date)
            patchCache(row)
            insertLog(itemID: itemID, from: before, to: 9, incorrectAnswers: 0, at: date)
        }
    }

    private func createMissingItemRows(level: Int, at date: Date) {
        var existing = Set(fetch(ItemProgress.self).map(\.itemID))
        createMissingItemRows(level: level, existing: &existing, at: date)
    }

    /// Creates a stage-0 row for each item of `level` whose ID is not in `existing`, and adds it.
    private func createMissingItemRows(level: Int, existing: inout Set<String>, at date: Date) {
        guard let levelModel = content.level(number: level) else { return }
        for item in levelModel.items where !existing.contains(item.id) {
            let row = insertItemRow(itemID: item.id)
            row.unlockedAt = date
            row.updatedAt = date
            existing.insert(item.id)
        }
    }

    private func insertItemRow(itemID: String) -> ItemProgress {
        statesCache = nil
        let row = ItemProgress()
        row.itemID = itemID
        context.insert(row)
        return row
    }

    private func insertLog(itemID: String, from: Int, to: Int, incorrectAnswers: Int, isReview: Bool = false, at date: Date) {
        let log = ReviewLog()
        log.isReview = isReview ? true : nil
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
        fetch(FetchDescriptor<T>())
    }

    private func fetch<T: PersistentModel>(_ descriptor: FetchDescriptor<T>) -> [T] {
        do {
            return try context.fetch(descriptor)
        } catch {
            Self.logger.error("Fetch failed: \(String(describing: error), privacy: .public)")
            return []
        }
    }

    private func count<T: PersistentModel>(_ descriptor: FetchDescriptor<T>) -> Int {
        do {
            return try context.fetchCount(descriptor)
        } catch {
            Self.logger.error("Count failed: \(String(describing: error), privacy: .public)")
            return 0
        }
    }

    /// Replaces the cached state of a row that was changed in place.
    private func patchCache(_ row: ItemProgress) {
        guard statesCache != nil, let index = cacheIndex[row.itemID] else {
            statesCache = nil
            return
        }
        statesCache?[index] = row.state
    }

    /// Saves. Drops the states cache unless every change was patched into it.
    private func persist(keepingCache: Bool = false) {
        if !keepingCache { statesCache = nil }
        do {
            try context.save()
        } catch {
            Self.logger.error("Save failed: \(String(describing: error), privacy: .public)")
        }
    }
}
