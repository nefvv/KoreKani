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

    @Test func retypingOnlyAfterWrongTypedAnswerAndSetting() throws {
        let model = appModel(stage: 5)
        // Stage 5 with a Korean keyboard types both facets, so the first question is typed.
        let plan = FacetPlanner.plan(stage: 5, koreanKeyboardAvailable: true, preferTiles: false)
        #expect(plan.allSatisfy { $0.mode.isTyping })
        let flow = flow(model)
        let question = try #require(flow.question)
        try #require(question.mode.isTyping)
        #expect(!flow.canRetype)
        let outcome = flow.submit(wrongText(for: question))
        guard case .wrong = outcome else { Issue.record("expected wrong, got \(String(describing: outcome))"); return }
        #expect(flow.canRetype)

        model.settings.allowCorrection = false
        #expect(!flow.canRetype)
        flow.retype()
        #expect(flow.outcome != nil)

        model.settings.allowCorrection = true
        flow.retype()
        #expect(flow.outcome == nil)
        #expect(flow.question == question)
        #expect(!flow.canRetype)
    }

    /// R7.9: the synonym is stored with the word, and the wrong answer it explains counts as right.
    @Test(arguments: [true, false])
    func newSynonymAcceptsTheWrongAnswer(allowed: Bool) throws {
        let model = appModel(stage: 5)
        model.settings.allowCorrection = allowed
        let flow = ReviewFlowModel(
            session: model.makeReviewSession(), allowCorrection: { model.allowCorrection },
            save: { model.save($0) }, storeSynonym: { model.addSynonym(itemID: $0, $1) }
        )
        while let question = flow.question, question.mode != .typingGerman {
            _ = flow.submit(Fixture.correctAnswer(to: question))
            flow.advance()
        }
        let question = try #require(flow.question)
        #expect(flow.submit(.text("Eigenwort")) == .wrong(diff: nil))
        #expect(!flow.addSynonym("한국"), "not German")
        #expect(flow.addSynonym(" Eigenwort "))
        #expect(model.state(for: question.itemID)?.userSynonyms == ["Eigenwort"])
        #expect(flow.outcome == (allowed ? .correct : .wrong(diff: nil)))
        #expect(!flow.addSynonym("eigenwort"), "already there")
    }

    /// A retyped answer counts as never wrong: the item goes up, is saved once with that stage,
    /// and the summary lists it as promoted (R5.11, R5.10).
    @Test func retypedItemIsSavedOnceWithItsPromotedStage() throws {
        let single = Fixture.content(itemsPerLevel: [1])
        let model = appModel(stage: 5, content: single)
        var saved: [ItemResult] = []
        let flow = flow(model, saved: { saved.append($0) })

        let first = try #require(flow.question)
        try #require(first.mode.isTyping)
        _ = flow.submit(wrongText(for: first))
        flow.retype()
        flow.retype()
        #expect(flow.submit(Fixture.correctAnswer(to: first)) == .correct)
        #expect(saved.isEmpty, "the item still has its second facet")
        flow.advance()

        let second = try #require(flow.question)
        #expect(second.facet != first.facet)
        #expect(flow.submit(Fixture.correctAnswer(to: second)) == .correct)
        #expect(flow.submit(Fixture.correctAnswer(to: second)) == nil, "a judged question takes no second answer")
        flow.retype()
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

    @Test func noRetypingAfterWrongMultipleChoice() throws {
        let model = appModel(stage: 1)
        let flow = flow(model)
        let question = try #require(flow.question)
        #expect(question.mode == .multipleChoice)
        let wrongID = try #require(question.options.first { $0.itemID != question.itemID }).itemID
        _ = flow.submit(.choice(itemID: wrongID))
        #expect(!flow.canRetype)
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

    // MARK: Stage change (feedback shows the move)

    /// Answers until the item completes; returns the stage change shown with the answer that did.
    private func changeAtCompletion(_ flow: ReviewFlowModel, firstWrong: Bool) throws -> StageChange? {
        var wrongPending = firstWrong
        for _ in 0..<20 {
            let question = try #require(flow.question)
            let before = flow.results.count
            if wrongPending {
                wrongPending = false
                _ = flow.submit(wrongText(for: question))
            } else {
                _ = flow.submit(Fixture.correctAnswer(to: question))
            }
            if flow.results.count > before { return flow.stageChange }
            #expect(flow.stageChange == nil, "an answer that completes nothing shows no change")
            flow.advance()
            #expect(flow.stageChange == nil, "cleared with the question")
        }
        return nil
    }

    @Test func allCorrectCompletionMovesUp() throws {
        let single = Fixture.content(itemsPerLevel: [1])
        let model = appModel(stage: 1, content: single)
        let flow = flow(model)
        let change = try changeAtCompletion(flow, firstWrong: false)
        #expect(change == StageChange(from: 1, to: 2))
        #expect(model.states.first?.stage == change?.to, "shows the saved stage")
        #expect(change?.direction == .up)
        flow.advance()
        #expect(flow.stageChange == nil)
    }

    @Test func partialFacetShowsNoChange() throws {
        let single = Fixture.content(itemsPerLevel: [1])
        let flow = flow(appModel(stage: 3, content: single))
        let first = try #require(flow.question)
        #expect(flow.submit(Fixture.correctAnswer(to: first)) == .correct)
        #expect(flow.results.isEmpty)
        #expect(flow.stageChange == nil)
    }

    @Test func mistakeThenCorrectCompletionMovesDown() throws {
        let single = Fixture.content(itemsPerLevel: [1])
        let model = appModel(stage: 3, content: single)
        let flow = flow(model)
        let change = try changeAtCompletion(flow, firstWrong: true)
        let result = try #require(flow.results.first)
        #expect(change == StageChange(from: 3, to: result.stageAfter))
        #expect(model.states.first?.stage == change?.to, "shows the saved stage")
        #expect(change?.direction == .down)
    }

    @Test func mistakeAtStageOneStaysSame() throws {
        let single = Fixture.content(itemsPerLevel: [1])
        let flow = flow(appModel(stage: 1, content: single))
        let change = try changeAtCompletion(flow, firstWrong: true)
        #expect(change == StageChange(from: 1, to: 1))
        #expect(change?.direction == .same)
    }

    @Test func retypingAndANewSynonymCompleteAnItemOnce() throws {
        let single = Fixture.content(itemsPerLevel: [1])
        let model = appModel(stage: 5, content: single)
        var saves = 0
        let flow = ReviewFlowModel(
            session: model.makeReviewSession(), allowCorrection: { true },
            save: { model.save($0); saves += 1 }, storeSynonym: { model.addSynonym(itemID: $0, $1) }
        )
        let first = try #require(flow.question)
        try #require(first.mode.isTyping)
        _ = flow.submit(wrongText(for: first))
        flow.retype()
        _ = flow.submit(Fixture.correctAnswer(to: first))
        #expect(flow.stageChange == nil, "second facet still open")
        flow.advance()
        let second = try #require(flow.question)
        // One of the two asks for the meaning: there the synonym explains the answer.
        if second.facet == .meaning {
            _ = flow.submit(.text("Eigenwort"))
            #expect(flow.addSynonym("Eigenwort"))
        } else {
            _ = flow.submit(wrongText(for: second))
            flow.retype()
            _ = flow.submit(Fixture.correctAnswer(to: second))
        }
        #expect(flow.stageChange == StageChange(from: 5, to: 6))
        #expect(saves == 1, "saved once")
        #expect(model.states.first?.stage == 6, "shows the saved stage")
        flow.advance()
        #expect(flow.stageChange == nil)
    }

    /// R5.5: without speed mode nothing goes on by itself, with or without a stage change; only
    /// the return key, "Weiter" or a banner tap do, and only speed mode skips the feedback.
    @Test func correctAnswerWaitsUnlessSpeedModeIsOn() throws {
        let flow = flow(appModel(stage: 1))
        let question = try #require(flow.question)
        #expect(flow.submit(Fixture.correctAnswer(to: question)) == .correct)
        #expect(flow.question?.id == question.id)
        #expect(flow.outcome == .correct)
        #expect(!QuizSpeedMode.continuesAtOnce(enabled: false, answered: .correct))
    }

    // MARK: "Nochmal tippen" for typed Korean (R5.11)

    /// R23.1: a practice session counts for the streak once, when it reaches its summary.
    @Test(arguments: [false, true])
    func finishedPracticeIsReportedOnce(practice: Bool) throws {
        let model = appModel(states: Fixture.states(content, level: 1, stage: 9, nextReview: nil))
        var finished = 0
        let running = ReviewFlowModel(
            session: model.makePracticeSession(.harvested),
            allowCorrection: { true },
            save: { _ in },
            isPractice: practice,
            practiceFinished: { finished += 1 }
        )
        while let question = running.question {
            #expect(finished == 0)
            _ = running.submit(Fixture.correctAnswer(to: question))
            running.advance()
        }
        running.end()
        #expect(running.screen == .summary)
        #expect(finished == (practice ? 1 : 0))
    }

    /// Leaving a practice session before any word is done does not count.
    @Test func abandonedPracticeIsNotReported() {
        let model = appModel(states: Fixture.states(content, level: 1, stage: 9, nextReview: nil))
        var finished = 0
        let running = ReviewFlowModel(
            session: model.makePracticeSession(.harvested),
            allowCorrection: { true },
            save: { _ in },
            isPractice: true,
            practiceFinished: { finished += 1 }
        )
        running.end()
        #expect(running.screen == .closed)
        #expect(finished == 0)
    }

    @Test(arguments: [false, true])
    func retypingAfterWrongTypedKorean(practice: Bool) throws {
        // Practice asks harvested words (stage 9), a review asks due ones.
        let model = practice
            ? appModel(states: Fixture.states(content, level: 1, stage: 9, nextReview: nil))
            : appModel(stage: 5)
        var saves = 0
        let running = ReviewFlowModel(
            session: practice ? model.makePracticeSession(.harvested) : model.makeReviewSession(),
            allowCorrection: { model.allowCorrection },
            save: { _ in saves += 1 },
            isPractice: practice
        )
        while let question = running.question, question.mode != .typingKorean {
            _ = running.submit(Fixture.correctAnswer(to: question))
            running.advance()
        }
        let question = try #require(running.question)
        try #require(question.mode == .typingKorean)
        guard case .wrong = running.submit(wrongText(for: question)) else {
            Issue.record("expected a wrong outcome")
            return
        }
        #expect(running.canRetype)
        #expect(QuizInput.offersRetype(question: question, outcome: running.outcome, canRetype: running.canRetype))
        running.retype()
        #expect(running.outcome == nil)
        #expect(running.submit(Fixture.correctAnswer(to: question)) == .correct)
        if practice { #expect(saves == 0) }
    }

    // MARK: "Letzte 10" (R5.12)

    @Test func wrapUpIsOfferedOnlyWhileWordsAreUnseen() {
        let ten = Fixture.content(itemsPerLevel: [10])
        #expect(!flow(appModel(stage: 1, content: ten)).canWrapUp)
    }

    @Test func wrapUpFinishesTheBegunWordsAndKeepsTheRestDue() throws {
        let many = Fixture.content(itemsPerLevel: [14])
        let model = appModel(stage: 1, content: many)
        var saved: [ItemResult] = []
        let flow = flow(model, saved: { saved.append($0) })
        let question = try #require(flow.question)
        #expect(flow.canWrapUp)

        flow.wrapUp()
        #expect(!flow.canWrapUp)
        #expect(flow.question?.id == question.id, "the current question stays")
        flow.wrapUp()

        answer(flow, until: 14)
        #expect(flow.screen == .summary)
        #expect(flow.progress == 1)
        #expect(saved.count == 10)
        let dropped = Set(model.states.map(\.itemID)).subtracting(saved.map(\.itemID))
        #expect(dropped.count == 4)
        for id in dropped { #expect(model.state(for: id)?.stage == 1) }
        #expect(model.dueCount == 4)
    }
}
