import Foundation
import KoreanCore
import SwiftData
import Testing
@testable import KoreKani

/// R13.5, R14.5, R15.3: marking known in the store, the placement flow, practice saves nothing.
@MainActor
@Suite("PlacementFlowTests")
struct PlacementFlowTests {
    private let date = Fixture.date

    private func model(content: Content, states: [ItemState] = []) -> AppModel {
        AppModel.preview(content: content, clock: FixedClock(date), defaults: Fixture.defaults()) { store, _, now in
            store.overwrite(states, at: now)
        }
    }

    // MARK: Store

    @Test func markKnownHarvestsUnlockedItemsAndKeepsStatistics() throws {
        let content = Fixture.content(itemsPerLevel: [3, 3])
        let store = try Fixture.store(content)
        store.reconcile(at: date)
        var reviewed = Fixture.states(content, level: 1, stage: 3, nextReview: date)[0]
        reviewed.correctResults = 2
        reviewed.userNote = "n"
        store.overwrite([reviewed], at: date)

        store.markKnown(itemIDs: [reviewed.itemID, Fixture.itemID(level: 2, index: 0)], at: date)

        let state = try #require(store.allStates().first { $0.itemID == reviewed.itemID })
        #expect(state.stage == 9)
        #expect(state.nextReviewAt == nil)
        #expect(state.burnedAt == date)
        #expect(state.correctResults == 2)
        #expect(state.userNote == "n")
        // Level 2 is locked: no row, nothing changes.
        #expect(store.allStates().allSatisfy { content.levelNumber(ofItem: $0.itemID) == 1 })
        let logs = try store.context.fetch(FetchDescriptor<ReviewLog>())
        #expect(logs.map { [$0.fromStage, $0.toStage] } == [[3, 9]])
    }

    @Test func markingEnoughWordsUnlocksTheNextLevel() throws {
        let content = Fixture.content(itemsPerLevel: [3, 3])
        let store = try Fixture.store(content)
        store.reconcile(at: date)
        store.markKnown(itemIDs: content.levels[0].items.map(\.id), at: date)
        #expect(store.unlockedLevels() == [1, 2])
        #expect(store.pendingLevelUp() == 2)
    }

    @Test func markLevelsKnownSkipsWithoutSheetsAndOpensTheNextLevel() throws {
        let content = Fixture.content(itemsPerLevel: [3, 3, 3, 3])
        let store = try Fixture.store(content)
        store.reconcile(at: date)

        store.markLevelsKnown(through: 2, at: date)

        #expect(store.unlockedLevels() == [1, 2, 3])
        let byLevel = Dictionary(grouping: store.allStates()) { content.levelNumber(ofItem: $0.itemID) ?? 0 }
        #expect(byLevel[1]?.allSatisfy { $0.stage == 9 } == true)
        #expect(byLevel[2]?.allSatisfy { $0.stage == 9 } == true)
        #expect(byLevel[3]?.allSatisfy { $0.stage == 0 } == true)
        // Only the level after the skipped ones gets a sheet.
        #expect(store.pendingLevelUp() == 3)
        #expect(store.pendingCompletion() == nil)
    }

    @Test func skippingTheLastLevelFlagsTheCompletionMessage() throws {
        let content = Fixture.content(itemsPerLevel: [3, 3])
        let store = try Fixture.store(content)
        store.reconcile(at: date)
        store.markLevelsKnown(through: 2, at: date)
        #expect(store.unlockedLevels() == [1, 2])
        #expect(store.pendingLevelUp() == nil)
        #expect(store.pendingCompletion() == 2)
    }

    @Test func harvestedWordsCanBeRelearned() throws {
        let content = Fixture.content(itemsPerLevel: [3])
        let store = try Fixture.store(content)
        store.reconcile(at: date)
        let id = Fixture.itemID(level: 1, index: 0)
        store.markKnown(itemIDs: [id], at: date)
        #expect(store.relearn(itemID: id, at: date))
        #expect(store.allStates().first { $0.itemID == id }?.stage == 1)
    }

    // MARK: Placement flow

    /// Answers every question right until the test ends.
    private func answerAllRight(_ flow: PlacementFlowModel) {
        flow.start()
        while let question = flow.question {
            _ = flow.submit(Fixture.correctAnswer(to: question))
            flow.advance()
        }
    }

    @Test func acceptingMarksThePassedLevels() {
        let content = Fixture.content(itemsPerLevel: [5, 5, 5])
        let model = model(content: content)
        let flow = PlacementFlowModel(model: model)
        #expect(flow.screen == .intro)
        flow.start()
        // Pass level 1, then fail level 2.
        for _ in 0..<4 {
            _ = flow.submit(Fixture.correctAnswer(to: flow.question!))
            flow.advance()
        }
        for _ in 0..<2 {
            _ = flow.submit(.choice(itemID: "none"))
            flow.advance()
        }
        #expect(flow.screen == .result)
        #expect(flow.lastPassedLevel == 1)
        #expect(flow.startLevel == 2)
        #expect(flow.wordsToMark == 5)
        // Nothing is applied before "Übernehmen" (R14.5).
        #expect(model.states.allSatisfy { $0.stage == 0 })

        flow.accept()
        #expect(flow.screen == .closed)
        #expect(model.unlockedLevels == [1, 2])
        #expect(model.harvestedCount(level: 1) == 5)
        #expect(model.harvestedCount(level: 2) == 0)
    }

    @Test func discardingChangesNothing() {
        let content = Fixture.content(itemsPerLevel: [5, 5])
        let model = model(content: content)
        let flow = PlacementFlowModel(model: model)
        answerAllRight(flow)
        #expect(flow.startLevel == nil)
        flow.discard()
        #expect(flow.screen == .closed)
        #expect(model.unlockedLevels == [1])
        #expect(model.states.allSatisfy { $0.stage == 0 })
    }

    @Test func endingFromTheIntroCloses() {
        let flow = PlacementFlowModel(model: model(content: Fixture.content(itemsPerLevel: [5])))
        flow.end()
        #expect(flow.screen == .closed)
    }

    @Test func endingDuringTheTestShowsTheResultSoFar() {
        let flow = PlacementFlowModel(model: model(content: Fixture.content(itemsPerLevel: [5, 5])))
        flow.start()
        _ = flow.submit(Fixture.correctAnswer(to: flow.question!))
        flow.advance()
        flow.end()
        #expect(flow.screen == .result)
        #expect(flow.lastPassedLevel == nil)
        #expect(flow.startLevel == 1)
    }

    // MARK: Practice (R15)

    @Test func practiceIsOfferedOnlyWithoutDueReviews() {
        let content = Fixture.content(itemsPerLevel: [4])
        let later = Fixture.states(content, level: 1, stage: 2, nextReview: date.addingTimeInterval(3600))
        #expect(model(content: content, states: later).showsPractice)
        #expect(model(content: content, states: later).practiceCount(.recentLessons) == 4)

        let due = Fixture.states(content, level: 1, stage: 2, nextReview: date.addingTimeInterval(-3600))
        #expect(!model(content: content, states: due).showsPractice)

        #expect(!model(content: content).showsPractice)
    }

    @Test func practiceSessionSavesNothing() {
        let content = Fixture.content(itemsPerLevel: [4])
        let states = Fixture.states(content, level: 1, stage: 9, nextReview: nil)
        let model = model(content: content, states: states)
        var saved: [ItemResult] = []
        let flow = ReviewFlowModel(
            session: model.makePracticeSession(.harvested),
            allowCorrection: { true },
            save: { saved.append($0) },
            isPractice: true
        )
        while let question = flow.question {
            _ = flow.submit(Fixture.correctAnswer(to: question))
            #expect(flow.stageChange == nil)
            flow.advance()
        }
        #expect(flow.screen == .summary)
        #expect(flow.results.count == 4)
        #expect(saved.isEmpty)
        #expect(model.states.allSatisfy { $0.stage == 9 && $0.correctResults == 0 })
    }

    /// R14.3 (findings 5): a wrong typed answer can be overruled, unless the setting forbids it.
    @Test func wrongTypedAnswersCanBeOverruled() throws {
        let model = model(content: Fixture.content(itemsPerLevel: [5, 5, 5]))
        model.settings.alwaysWrite = true
        let flow = PlacementFlowModel(model: model)
        flow.start()
        #expect(flow.question?.mode == .typingGerman)
        _ = flow.submit(.text("ganz falsch"))
        model.settings.allowCorrection = false
        #expect(!flow.canCorrect)
        flow.correct()
        #expect(flow.outcome == .wrong(diff: nil))
        model.settings.allowCorrection = true
        #expect(flow.canCorrect)
        flow.correct()
        #expect(flow.outcome == .correct)
        #expect(!flow.canCorrect)
    }
}
