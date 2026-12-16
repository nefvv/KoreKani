import Foundation
import KoreanCore
import SwiftData
import Testing
@testable import KoreKani

/// T5.1, T5.2 and design §10 "App": the store on an in-memory container.
@MainActor
struct ProgressStoreTests {
    private let date = Fixture.date

    private func rows<T: PersistentModel>(_ type: T.Type, in store: ProgressStore) throws -> [T] {
        try store.context.fetch(FetchDescriptor<T>())
    }

    // MARK: - T5.1

    @Test func itemProgressRoundTrips() throws {
        let container = try ProgressStore.makeContainer(inMemory: true)
        let row = ItemProgress()
        row.itemID = "w.mul"
        row.stage = 3
        row.nextReviewAt = date
        row.userSynonyms = ["Wasser"]
        row.userNote = "Notiz"
        row.updatedAt = date
        container.mainContext.insert(row)
        try container.mainContext.save()

        let fetched = try ModelContext(container).fetch(FetchDescriptor<ItemProgress>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.itemID == "w.mul")
        #expect(fetched.first?.stage == 3)
        #expect(fetched.first?.nextReviewAt == date)
        #expect(fetched.first?.userSynonyms == ["Wasser"])
        #expect(fetched.first?.userNote == "Notiz")
    }

    // MARK: - Reconciliation

    @Test func firstLaunchUnlocksLevelOneWithLessonReadyItems() throws {
        let content = Fixture.content(itemsPerLevel: [3, 4])
        let store = try Fixture.store(content)
        store.reconcile(at: date)

        #expect(store.unlockedLevels() == [1])
        #expect(store.allStates().map(\.itemID) == content.levels[0].items.map(\.id))
        #expect(store.allStates().allSatisfy { $0.stage == 0 && $0.unlockedAt == date })
        #expect(store.pendingLevelUp() == nil)
        #expect(store.pendingCompletion() == nil)
    }

    @Test func reconcileTwiceChangesNothing() throws {
        let content = Fixture.content(itemsPerLevel: [3, 4])
        let store = try Fixture.store(content)
        store.reconcile(at: date)
        store.passLesson(itemID: Fixture.itemID(level: 1, index: 0), at: date)
        let states = store.allStates()
        let itemRows = try rows(ItemProgress.self, in: store).count
        let levelRows = try rows(LevelProgress.self, in: store).count

        store.reconcile(at: date.addingTimeInterval(3600))

        #expect(store.allStates() == states)
        #expect(try rows(ItemProgress.self, in: store).count == itemRows)
        #expect(try rows(LevelProgress.self, in: store).count == levelRows)
    }

    @Test func itemAddedToUnlockedLevelBecomesLessonReady() throws {
        let old = Fixture.content(itemsPerLevel: [3])
        let store = try Fixture.store(old)
        store.reconcile(at: date)
        store.passLesson(itemID: Fixture.itemID(level: 1, index: 0), at: date)

        let later = date.addingTimeInterval(86_400)
        let updated = ProgressStore(container: store.container, content: Fixture.content(itemsPerLevel: [4]))
        updated.reconcile(at: later)

        let states = updated.allStates()
        #expect(states.count == 4)
        #expect(states.first { $0.itemID == Fixture.itemID(level: 1, index: 3) }?.stage == 0)
        #expect(states.first { $0.itemID == Fixture.itemID(level: 1, index: 3) }?.unlockedAt == later)
        #expect(states.first { $0.itemID == Fixture.itemID(level: 1, index: 0) }?.stage == 1)
    }

    @Test func orphanedRowStaysButIsIgnored() throws {
        let removed = Fixture.itemID(level: 1, index: 1)
        let store = try Fixture.store(Fixture.content(itemsPerLevel: [3]))
        store.reconcile(at: date)

        let updated = ProgressStore(container: store.container, content: Fixture.content(itemsPerLevel: [3], dropping: [removed]))
        updated.reconcile(at: date)

        #expect(try rows(ItemProgress.self, in: updated).contains { $0.itemID == removed })
        #expect(!updated.allStates().contains { $0.itemID == removed })
        #expect(updated.allStates().count == 2)
    }

    @Test func levelAddedAfterTheLastWasCompleteUnlocks() throws {
        let old = Fixture.content(itemsPerLevel: [10])
        let store = try Fixture.store(old)
        store.reconcile(at: date)
        store.overwrite(Fixture.states(old, level: 1, stage: 5, nextReview: date.addingTimeInterval(86_400)), at: date)
        store.reconcile(at: date)
        #expect(store.pendingCompletion() == 1)
        store.markCompletionShown(level: 1)
        #expect(store.pendingCompletion() == nil)

        let updated = ProgressStore(container: store.container, content: Fixture.content(itemsPerLevel: [10, 5]))
        updated.reconcile(at: date)

        #expect(updated.unlockedLevels() == [1, 2])
        #expect(updated.pendingLevelUp() == 2)
        #expect(updated.pendingCompletion() == nil)
        #expect(updated.allStates().filter { $0.stage == 0 }.count == 5)
    }

    // MARK: - Uniqueness

    @Test func fetchOrCreateNeverDuplicates() throws {
        let store = try Fixture.store(Fixture.content(itemsPerLevel: [3, 2]))
        store.reconcile(at: date)
        store.unlock(level: 1, at: date)
        store.unlock(level: 2, at: date)
        store.unlock(level: 2, at: date)

        #expect(try rows(ItemProgress.self, in: store).count == 5)
        #expect(try rows(LevelProgress.self, in: store).count == 2)
    }

    @Test func dedupeKeepsHigherStageThenLaterUpdate() throws {
        let store = try Fixture.store(Fixture.content(itemsPerLevel: [3]))
        let id = Fixture.itemID(level: 1, index: 0)
        let copies: [(stage: Int, updated: TimeInterval)] = [(2, 300), (3, 100), (3, 200)]
        for copy in copies {
            let row = ItemProgress()
            row.itemID = id
            row.stage = copy.stage
            row.updatedAt = date.addingTimeInterval(copy.updated)
            store.context.insert(row)
        }
        for shown in [false, true] {
            let level = LevelProgress()
            level.level = 1
            level.levelUpShown = shown
            store.context.insert(level)
        }
        try store.context.save()

        store.reconcile(at: date)

        let kept = try rows(ItemProgress.self, in: store).filter { $0.itemID == id }
        #expect(kept.count == 1)
        #expect(kept.first?.stage == 3)
        #expect(kept.first?.updatedAt == date.addingTimeInterval(200))
        let levels = try rows(LevelProgress.self, in: store)
        #expect(levels.count == 1)
        #expect(levels.first?.levelUpShown == true)
        #expect(try rows(ItemProgress.self, in: store).count == 3)
    }

    // MARK: - Mutations

    @Test func passLessonMovesToStageOneFourHoursAfterTheFullHour() throws {
        let store = try Fixture.store(Fixture.content(itemsPerLevel: [3]))
        store.reconcile(at: date)
        let id = Fixture.itemID(level: 1, index: 0)
        store.passLesson(itemID: id, at: date)

        let state = try #require(store.allStates().first { $0.itemID == id })
        #expect(state.stage == 1)
        #expect(state.startedAt == date)
        #expect(state.nextReviewAt == Fixture.fourHoursAfterFullHour)
        #expect(state.correctResults == 0 && state.incorrectResults == 0)

        store.passLesson(itemID: id, at: date.addingTimeInterval(7200))
        #expect(store.allStates().first { $0.itemID == id } == state)
    }

    @Test func saveAppliesSRSAndWritesLog() throws {
        let content = Fixture.content(itemsPerLevel: [3])
        let store = try Fixture.store(content)
        store.reconcile(at: date)
        let id = Fixture.itemID(level: 1, index: 0)
        store.overwrite([ItemState(itemID: id, stage: 6, nextReviewAt: date)], at: date)

        store.save(result: ItemResult(itemID: id, stageBefore: 6, incorrectAnswers: 2), at: date)

        let state = try #require(store.allStates().first { $0.itemID == id })
        #expect(state.stage == 4)
        #expect(state.incorrectResults == 1)
        #expect(state.nextReviewAt == SRSEngine.nextReviewDate(forStage: 4, answeredAt: date))
        let log = try #require(try rows(ReviewLog.self, in: store).first)
        #expect((log.itemID, log.fromStage, log.toStage, log.incorrectAnswers) == (id, 6, 4, 2))
        #expect(try store.context.fetch(FetchDescriptor<ItemProgress>()).first { $0.itemID == id }?.updatedAt == date)
    }

    @Test func saveIgnoresItemsNotInReview() throws {
        let store = try Fixture.store(Fixture.content(itemsPerLevel: [3]))
        store.reconcile(at: date)
        let before = store.allStates()
        store.save(result: ItemResult(itemID: Fixture.itemID(level: 1, index: 0), stageBefore: 0, incorrectAnswers: 0), at: date)
        #expect(store.allStates() == before)
        #expect(try rows(ReviewLog.self, in: store).isEmpty)
    }

    @Test func saveUnlocksNextLevelAtThreshold() throws {
        let content = Fixture.content(itemsPerLevel: [10, 4])
        let store = try Fixture.store(content)
        store.reconcile(at: date)
        var states = Fixture.states(content, level: 1, stage: 5, nextReview: date.addingTimeInterval(86_400))
        states[8].stage = 4
        states[8].nextReviewAt = date
        states[9].stage = 1
        store.overwrite(states, at: date)
        store.reconcile(at: date)
        #expect(store.unlockedLevels() == [1])

        store.save(result: ItemResult(itemID: states[8].itemID, stageBefore: 4, incorrectAnswers: 0), at: date)

        #expect(store.unlockedLevels() == [1, 2])
        #expect(store.pendingLevelUp() == 2)
        #expect(store.allStates().filter { content.levelNumber(ofItem: $0.itemID) == 2 }.allSatisfy { $0.stage == 0 })
        store.markLevelUpShown(level: 2)
        #expect(store.pendingLevelUp() == nil)
    }

    @Test func relearnMovesHarvestedItemBackToStageOne() throws {
        let store = try Fixture.store(Fixture.content(itemsPerLevel: [3]))
        store.reconcile(at: date)
        let id = Fixture.itemID(level: 1, index: 0)
        store.overwrite([ItemState(itemID: id, stage: 9, startedAt: date, burnedAt: date, correctResults: 7, incorrectResults: 2, userSynonyms: ["x"], userNote: "n")], at: date)

        #expect(store.relearn(itemID: id, at: date))

        let state = try #require(store.allStates().first { $0.itemID == id })
        #expect(state.stage == 1)
        #expect(state.nextReviewAt == Fixture.fourHoursAfterFullHour)
        #expect(state.burnedAt == nil)
        #expect((state.correctResults, state.incorrectResults) == (7, 2))
        #expect(state.userSynonyms == ["x"] && state.userNote == "n")
        let log = try #require(try rows(ReviewLog.self, in: store).first)
        #expect((log.fromStage, log.toStage, log.incorrectAnswers) == (9, 1, 0))
    }

    @Test(arguments: [0, 1, 5, 8])
    func relearnIsRefusedBelowStageNine(stage: Int) throws {
        let store = try Fixture.store(Fixture.content(itemsPerLevel: [3]))
        store.reconcile(at: date)
        let id = Fixture.itemID(level: 1, index: 0)
        store.overwrite([ItemState(itemID: id, stage: stage, nextReviewAt: stage > 0 ? date : nil)], at: date)
        let before = store.allStates()

        #expect(!store.relearn(itemID: id, at: date))
        #expect(store.allStates() == before)
        #expect(try rows(ReviewLog.self, in: store).isEmpty)
    }

    @Test func synonymsAndNoteAreStored() throws {
        let store = try Fixture.store(Fixture.content(itemsPerLevel: [3]))
        store.reconcile(at: date)
        let id = Fixture.itemID(level: 1, index: 2)
        let later = date.addingTimeInterval(60)
        store.updateSynonyms(itemID: id, ["Flüssigkeit"], at: later)
        store.updateNote(itemID: id, "Merkhilfe", at: later)

        let state = try #require(store.allStates().first { $0.itemID == id })
        #expect(state.userSynonyms == ["Flüssigkeit"])
        #expect(state.userNote == "Merkhilfe")
        #expect(try rows(ItemProgress.self, in: store).first { $0.itemID == id }?.updatedAt == later)
    }

    @Test func resetReturnsToFirstLaunchState() throws {
        let content = Fixture.content(itemsPerLevel: [3, 2])
        let store = try Fixture.store(content)
        store.reconcile(at: date)
        let id = Fixture.itemID(level: 1, index: 0)
        store.passLesson(itemID: id, at: date)
        store.updateSynonyms(itemID: id, ["x"], at: date)
        store.unlock(level: 2, at: date)
        store.overwrite([ItemState(itemID: id, stage: 2, nextReviewAt: date)], at: date)
        store.save(result: ItemResult(itemID: id, stageBefore: 2, incorrectAnswers: 0), at: date)

        store.resetAll(at: date)

        #expect(store.unlockedLevels() == [1])
        #expect(store.allStates().count == 3)
        #expect(store.allStates().allSatisfy { $0.stage == 0 && $0.userSynonyms.isEmpty })
        #expect(try rows(ReviewLog.self, in: store).isEmpty)
        #expect(store.pendingLevelUp() == nil)
    }

    // MARK: - DEBUG helpers (R12.1)

    @Test func makeAllDueAndUnlockNextLevel() throws {
        let content = Fixture.content(itemsPerLevel: [3, 2])
        let store = try Fixture.store(content)
        store.reconcile(at: date)
        store.overwrite([
            ItemState(itemID: Fixture.itemID(level: 1, index: 0), stage: 3, nextReviewAt: date.addingTimeInterval(86_400)),
            ItemState(itemID: Fixture.itemID(level: 1, index: 1), stage: 9, burnedAt: date),
        ], at: date)

        store.makeAllDue(at: date)
        #expect(store.allStates().filter { $0.isDue(at: date) }.map(\.itemID) == [Fixture.itemID(level: 1, index: 0)])

        #expect(store.unlockNextLevel(at: date))
        #expect(store.unlockedLevels() == [1, 2])
        #expect(store.pendingLevelUp() == 2)
        #expect(!store.unlockNextLevel(at: date))
    }

    // MARK: - Vacation (R17.3)

    @Test func shiftReviewsMovesOnlyScheduledReviewsWithoutLogs() throws {
        let content = Fixture.content(itemsPerLevel: [3])
        let store = try Fixture.store(content)
        store.reconcile(at: date)
        let due = date.addingTimeInterval(3600)
        let end = date.addingTimeInterval(5 * 86_400)
        let ids = (0..<3).map { Fixture.itemID(level: 1, index: $0) }
        store.overwrite([
            ItemState(itemID: ids[0], stage: 3, nextReviewAt: due),
            ItemState(itemID: ids[1], stage: 9, burnedAt: date),
        ], at: date)
        let before = store.allStates()
        #expect(before.first { $0.itemID == ids[0] }?.nextReviewAt == due)

        store.shiftReviews(by: 5 * 86_400, at: end)

        let after = store.allStates()
        #expect(after.first { $0.itemID == ids[0] }?.nextReviewAt == due.addingTimeInterval(5 * 86_400))
        #expect(after.first { $0.itemID == ids[0] }?.stage == 3)
        #expect(after.first { $0.itemID == ids[1] } == before.first { $0.itemID == ids[1] })
        #expect(after.first { $0.itemID == ids[2] }?.nextReviewAt == nil)
        #expect(try rows(ReviewLog.self, in: store).isEmpty)
        let row = try #require(try rows(ItemProgress.self, in: store).first { $0.itemID == ids[0] })
        #expect(row.nextReviewAt == due.addingTimeInterval(5 * 86_400))
        // Like every other write, a moved row is stamped (dedupe of design §4); unmoved rows not.
        #expect(row.updatedAt == end)
        let harvested = try #require(try rows(ItemProgress.self, in: store).first { $0.itemID == ids[1] })
        #expect(harvested.updatedAt == date)
    }
}
