import Foundation
import KoreanCore
import SQLite3
import SwiftData
import Testing
@testable import KoreKani

/// The migration plan as the app shipped it before V2 (only V1, no stages). Stores on devices
/// were created with exactly this plan and `Schema(versionedSchema: SchemaV1.self)`.
private enum ShippedV1MigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

/// Design §15, T15.1: an existing on-disk V1 store opens with the current schema and keeps every
/// row and field; old logs never count for the Lern-Sperre.
@MainActor
struct SchemaMigrationTests {
    private let date = Fixture.date
    private let content = Fixture.content(itemsPerLevel: [3, 2])

    private func id(_ level: Int, _ index: Int) -> String { Fixture.itemID(level: level, index: index) }

    /// A store file in its own temporary folder (SQLite adds -shm/-wal next to it).
    private func makeStoreURL() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: "korekani-migration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appending(path: "default.store")
    }

    /// Writes a learner's V1 data the way the shipped app did: level 1 learned, level 2 unlocked.
    private func writeShippedV1Store(at url: URL) throws {
        let schema = Schema(versionedSchema: SchemaV1.self)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: ShippedV1MigrationPlan.self,
            configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)]
        )
        let context = container.mainContext
        let items: [(String, Int, Date?, Date?, Date?)] = [
            (id(1, 0), 5, date.addingTimeInterval(-9 * 86_400), date.addingTimeInterval(3600), nil),
            (id(1, 1), 9, date.addingTimeInterval(-60 * 86_400), nil, date.addingTimeInterval(-86_400)),
            (id(1, 2), 1, date.addingTimeInterval(-3600), date.addingTimeInterval(-60), nil),
            (id(2, 0), 0, nil, nil, nil),
            (id(2, 1), 0, nil, nil, nil),
        ]
        for (itemID, stage, started, next, burned) in items {
            let row = SchemaV1.ItemProgress()
            row.itemID = itemID
            row.stage = stage
            row.unlockedAt = date.addingTimeInterval(-90 * 86_400)
            row.startedAt = started
            row.nextReviewAt = next
            row.burnedAt = burned
            row.correctResults = stage * 2
            row.incorrectResults = stage
            row.userSynonyms = stage == 5 ? ["Wasser", "Getränk"] : []
            row.userNote = stage == 5 ? "Notiz" : ""
            row.updatedAt = date.addingTimeInterval(-60)
            context.insert(row)
        }
        for level in [1, 2] {
            let row = SchemaV1.LevelProgress()
            row.level = level
            row.unlockedAt = date.addingTimeInterval(Double(-level) * 86_400)
            row.levelUpShown = true
            row.completionShown = level == 1
            context.insert(row)
        }
        // A real review answered today and a relearn: V1 could not tell them apart.
        for (itemID, from, to) in [(id(1, 0), 4, 5), (id(1, 1), 9, 1)] {
            let log = SchemaV1.ReviewLog()
            log.itemID = itemID
            log.reviewedAt = date.addingTimeInterval(-600)
            log.fromStage = from
            log.toStage = to
            log.incorrectAnswers = 1
            context.insert(log)
        }
        try context.save()
    }

    /// The column names of `table` in the store file, read with SQLite itself (not SwiftData),
    /// so the test sees what is really on disk.
    private func columns(of table: String, in url: URL) -> Set<String> {
        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        guard sqlite3_open_v2(url.path(), &db, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK else { return [] }
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, "PRAGMA table_info(\(table))", -1, &statement, nil) == SQLITE_OK else { return [] }
        var names: Set<String> = []
        while sqlite3_step(statement) == SQLITE_ROW {
            if let name = sqlite3_column_text(statement, 1) { names.insert(String(cString: name)) }
        }
        return names
    }

    @Test func aShippedV1StoreOpensWithTheCurrentSchemaAndKeepsAllProgress() throws {
        let url = try makeStoreURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try writeShippedV1Store(at: url)
        // On disk is a V1 store: the log table has no `isReview` column yet.
        let before = columns(of: "ZREVIEWLOG", in: url)
        #expect(before.contains("ZITEMID") && before.contains("ZTOSTAGE"))
        #expect(!before.contains("ZISREVIEW"))
        #expect(columns(of: "ZITEMPROGRESS", in: url).contains("ZSTAGE"))

        // The app's launch path: the current container, then reconciliation.
        let store = ProgressStore(container: try ProgressStore.makeContainer(url: url), content: content)
        store.reconcile(at: date)
        #expect(columns(of: "ZREVIEWLOG", in: url).contains("ZISREVIEW"))

        let states = Dictionary(uniqueKeysWithValues: store.allStates().map { ($0.itemID, $0) })
        #expect(states.count == 5)
        let learned = try #require(states[id(1, 0)])
        #expect(learned.stage == 5)
        #expect(learned.startedAt == date.addingTimeInterval(-9 * 86_400))
        #expect(learned.nextReviewAt == date.addingTimeInterval(3600))
        #expect(learned.correctResults == 10)
        #expect(learned.incorrectResults == 5)
        #expect(learned.userSynonyms == ["Wasser", "Getränk"])
        #expect(learned.userNote == "Notiz")
        #expect(learned.unlockedAt == date.addingTimeInterval(-90 * 86_400))
        #expect(states[id(1, 1)]?.stage == 9)
        #expect(states[id(1, 1)]?.burnedAt == date.addingTimeInterval(-86_400))
        #expect(states[id(1, 2)]?.stage == 1)
        #expect(states[id(2, 0)]?.stage == 0)
        #expect(store.unlockedLevels() == [1, 2])
        #expect(store.pendingLevelUp() == nil)

        let levels = try store.context.fetch(FetchDescriptor<LevelProgress>())
        #expect(levels.count == 2)
        #expect(levels.first { $0.level == 1 }?.completionShown == true)
        #expect(levels.first { $0.level == 2 }?.unlockedAt == date.addingTimeInterval(-2 * 86_400))

        let logs = try store.context.fetch(FetchDescriptor<ReviewLog>())
        #expect(logs.count == 2)
        #expect(logs.allSatisfy { $0.isReview == nil && $0.incorrectAnswers == 1 })
        // Logs from before the update never count, not even today's.
        #expect(store.learningDayCounts(since: date.addingTimeInterval(-3600)).reviews == 0)

        // The migrated store takes new data: a review answered after the update counts.
        store.save(result: ItemResult(itemID: id(1, 2), stageBefore: 1, incorrectAnswers: 0), at: date)
        #expect(store.learningDayCounts(since: date.addingTimeInterval(-3600)).reviews == 1)
    }

    @Test func aMigratedStoreOpensAgainOnTheNextLaunch() throws {
        let url = try makeStoreURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try writeShippedV1Store(at: url)
        do {
            let store = ProgressStore(container: try ProgressStore.makeContainer(url: url), content: content)
            store.reconcile(at: date)
            store.save(result: ItemResult(itemID: id(1, 2), stageBefore: 1, incorrectAnswers: 0), at: date)
        }
        let store = ProgressStore(container: try ProgressStore.makeContainer(url: url), content: content)
        store.reconcile(at: date)
        #expect(store.allStates().count == 5)
        #expect(store.allStates().first { $0.itemID == id(1, 0) }?.userNote == "Notiz")
        let logs = try store.context.fetch(FetchDescriptor<ReviewLog>())
        #expect(logs.count == 3)
        #expect(logs.filter { $0.isReview == true }.count == 1)
        #expect(store.learningDayCounts(since: date.addingTimeInterval(-3600)).reviews == 1)
    }
}
