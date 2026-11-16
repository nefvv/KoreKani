import Foundation
import Testing
import KoreanCore
@testable import KoreKani

@MainActor
@Suite("ReviewFlowModelTests")
struct ReviewFlowModelTests {
    private let content = Fixture.content(itemsPerLevel: [4])

    private func appModel(stage: Int, content: Content? = nil, clock: FixedClock = FixedClock(Fixture.date)) -> AppModel {
        let content = content ?? self.content
        let states = Fixture.states(content, level: 1, stage: stage, nextReview: Fixture.date.addingTimeInterval(-3600))
        return appModel(states: states, content: content, clock: clock)
    }

    /// The Korean keyboard is set explicitly: stage 5–8 Recall is typed only with it (R10.1).
    private func appModel(states: [ItemState], content: Content? = nil, clock: FixedClock = FixedClock(Fixture.date)) -> AppModel {
        AppModel.preview(
            content: content ?? self.content,
            clock: clock,
            defaults: Fixture.defaults(),
            keyboard: FixedKeyboardDetector(isKoreanKeyboardActive: true)
        ) { store, _, now in
            store.overwrite(states, at: now)
        }
    }

    /// Stage and next review per item, to show that nothing was written.
    private func schedule(_ model: AppModel) -> [String: ItemStateSnapshot] {
        Dictionary(uniqueKeysWithValues: model.states.map { ($0.itemID, ItemStateSnapshot(stage: $0.stage, nextReviewAt: $0.nextReviewAt)) })
    }

    private struct ItemStateSnapshot: Equatable {
        let stage: Int
        let nextReviewAt: Date?
    }

    private func flow(_ model: AppModel, saved: ((ItemResult) -> Void)? = nil) -> ReviewFlowModel {
        ReviewFlowModel(
            session: model.makeReviewSession(),
            allowCorrection: { model.allowCorrection },
            save: { saved?($0); model.save($0) }
        )
    }

    /// Answers correctly until `count` results exist.
    private func answer(_ flow: ReviewFlowModel, until count: Int) {
        while flow.results.count < count, let question = flow.question {
            _ = flow.submit(Fixture.correctAnswer(to: question))
            flow.advance()
        }
    }

    private func wrongText(for question: Question) -> Answer {
        .text(question.facet == .meaning ? "zzzzqq" : "뷁뷁")
    }

    @Test func eachResultSavedOnceAndImmediately() {
        let model = appModel(stage: 1)
        var saved: [ItemResult] = []
        let flow = flow(model, saved: { saved.append($0) })
        answer(flow, until: 1)
        #expect(saved.count == 1)
        #expect(flow.screen == .asking)
        answer(flow, until: 4)
        #expect(saved == flow.results)
        #expect(Set(saved.map(\.itemID)).count == 4)
    }

    @Test func endingEarlyKeepsSavedAndLeavesRestDue() {
        let model = appModel(stage: 1)
        let flow = flow(model)
        answer(flow, until: 1)
        let done = flow.results[0]
        flow.end()

        #expect(flow.screen == .summary)
        #expect(model.state(for: done.itemID)?.stage == done.stageAfter)
        #expect(done.stageAfter == 2)
        let rest = model.states.filter { $0.itemID != done.itemID }
        #expect(rest.allSatisfy { $0.stage == 1 && $0.isDue(at: model.now) })
        #expect(model.dueCount == 3)
    }

    @Test func finishingNormallyShowsSummary() {
        let model = appModel(stage: 1)
        let flow = flow(model)
        answer(flow, until: 4)
        #expect(flow.screen == .summary)
        #expect(flow.results.count == 4)
        #expect(model.dueCount == 0)
    }

    @Test func endingWithNothingDeterminedClosesWithoutSummary() {
        let model = appModel(stage: 1)
        let flow = flow(model)
        flow.end()
        #expect(flow.screen == .closed)
        #expect(model.dueCount == 4)
    }

    @Test func emptySessionClosesAtOnce() {
        let model = appModel(stage: 1)
        let empty = ReviewFlowModel(session: ReviewSession(entries: [], context: SessionBuilder.context(states: model.states, content: content), rng: SeededGenerator(seed: 1)), allowCorrection: { true }, save: { _ in })
        #expect(empty.screen == .closed)
    }

    @Test func correctionOnlyAfterWrongTypedAnswerAndSetting() throws {
        let model = appModel(stage: 5)
        // Stage 5 with a Korean keyboard types both facets, so the first question is typed.
        let plan = FacetPlanner.plan(stage: 5, koreanKeyboardAvailable: true, preferTiles: false)
        #expect(plan.allSatisfy { $0.mode.isTyping })
        let flow = flow(model)
        let question = try #require(flow.question)
        try #require(question.mode.isTyping)
        #expect(!flow.canCorrect)
        let outcome = flow.submit(wrongText(for: question))
        guard case .wrong = outcome else { Issue.record("expected wrong, got \(String(describing: outcome))"); return }
        #expect(flow.canCorrect)

        model.settings.allowCorrection = false
        #expect(!flow.canCorrect)
        flow.correct()
        #expect(flow.outcome != .correct)

        model.settings.allowCorrection = true
        flow.correct()
        #expect(flow.outcome == .correct)
        #expect(!flow.canCorrect)
    }

    /// A corrected answer counts as never wrong: the item goes up, is saved once with that stage,
    /// and the summary lists it as promoted (R5.11, R5.10).
    @Test func correctedItemIsSavedOnceWithItsPromotedStage() throws {
        let single = Fixture.content(itemsPerLevel: [1])
        let model = appModel(stage: 5, content: single)
        var saved: [ItemResult] = []
        let flow = flow(model, saved: { saved.append($0) })

        let first = try #require(flow.question)
        try #require(first.mode.isTyping)
        _ = flow.submit(wrongText(for: first))
        flow.correct()
        flow.correct()
        #expect(saved.isEmpty, "the item still has its second facet")
        flow.advance()

        let second = try #require(flow.question)
        #expect(second.facet != first.facet)
        #expect(flow.submit(Fixture.correctAnswer(to: second)) == .correct)
        #expect(flow.submit(Fixture.correctAnswer(to: second)) == nil, "a judged question takes no second answer")
        flow.correct()
        flow.advance()

        #expect(flow.screen == .summary)
        let result = try #require(saved.first)
        #expect(saved.count == 1)
        #expect(result.incorrectAnswers == 0)
        #expect(result.stageAfter == 6)
        #expect(model.state(for: result.itemID)?.stage == 6)
        let summary = ReviewSummary(results: flow.results)
        #expect(summary.correct == 1 && summary.wrong == 0)
        #expect(summary.promoted == [result])
    }

    /// Stage 3 asks Meaning and Recall. Ending after one of the two facets saves nothing: the
    /// item keeps its stage and stays due, whether the answer was right or wrong (R5.9).
    @Test func halfAnsweredItemsStayUnchangedAndDue() throws {
        let model = appModel(stage: 3)
        let before = schedule(model)
        var saved: [ItemResult] = []
        let flow = flow(model, saved: { saved.append($0) })

        let wrongQuestion = try #require(flow.question)
        let answer: Answer
        if wrongQuestion.mode == .multipleChoice {
            answer = .choice(itemID: try #require(wrongQuestion.options.first { $0.itemID != wrongQuestion.itemID }?.itemID))
        } else {
            answer = .text("뷁뷁")
        }
        guard case .wrong = flow.submit(answer) else { Issue.record("expected wrong"); return }
        flow.advance()

        let rightQuestion = try #require(flow.question)
        #expect(rightQuestion.itemID != wrongQuestion.itemID)
        #expect(flow.submit(Fixture.correctAnswer(to: rightQuestion)) == .correct)
        flow.advance()
        #expect(flow.progress > 0)
        flow.end()

        #expect(saved.isEmpty)
        #expect(flow.screen == .closed)
        #expect(schedule(model) == before)
        #expect(model.dueCount == 4)
    }

    /// R5.2: the session holds the items due when it started; items that fall due during the
    /// session (the model refreshes its clock every minute) do not join it.
    @Test func itemsDueLaterDoNotJoinTheRunningSession() {
        let clock = FixedClock(Fixture.date)
        let states = Fixture.states(content, level: 1, stage: 1, nextReview: Fixture.date.addingTimeInterval(-3600)).enumerated().map { index, state in
            var state = state
            if index >= 2 { state.nextReviewAt = Fixture.date.addingTimeInterval(600) }
            return state
        }
        let model = appModel(states: states, clock: clock)
        #expect(model.dueCount == 2)
        let flow = flow(model)
        clock.advance(by: 3600)
        model.refresh()
        #expect(model.dueCount == 4)

        answer(flow, until: 4)
        #expect(flow.screen == .summary)
        #expect(flow.results.count == 2)
        #expect(model.dueCount == 2)
    }

    @Test func noCorrectionAfterWrongMultipleChoice() throws {
        let model = appModel(stage: 1)
        let flow = flow(model)
        let question = try #require(flow.question)
        #expect(question.mode == .multipleChoice)
        let wrongID = try #require(question.options.first { $0.itemID != question.itemID }).itemID
        _ = flow.submit(.choice(itemID: wrongID))
        #expect(!flow.canCorrect)
    }

    @Test func summaryCountsAndLists() {
        let results = [
            ItemResult(itemID: "a", stageBefore: 1, incorrectAnswers: 0),
            ItemResult(itemID: "b", stageBefore: 4, incorrectAnswers: 0),
            ItemResult(itemID: "c", stageBefore: 5, incorrectAnswers: 3),
            ItemResult(itemID: "d", stageBefore: 1, incorrectAnswers: 1),
        ]
        let summary = ReviewSummary(results: results)
        #expect(summary.correct == 2)
        #expect(summary.wrong == 2)
        #expect(summary.promoted.map(\.itemID) == ["a", "b"])
        #expect(summary.demoted.map(\.itemID) == ["c"])
    }
}
