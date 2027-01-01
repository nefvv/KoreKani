import Testing
import Foundation
import KoreanCore
@testable import KoreKani

@Suite("LessonFlowModelTests")
@MainActor
struct LessonFlowModelTests {
    private func makeModel(items: Int = 5) -> AppModel {
        AppModel.preview(
            content: Fixture.content(itemsPerLevel: [items]),
            clock: FixedClock(Fixture.date),
            defaults: Fixture.defaults()
        )
    }

    private func stage(_ model: AppModel, _ index: Int) -> Int? {
        model.state(for: Fixture.itemID(level: 1, index: index))?.stage
    }

    private func wrongAnswer(to question: Question) -> Answer {
        let other = question.options.first { $0.itemID != question.itemID }!
        return .choice(itemID: other.itemID)
    }

    @Test func cardNavigationAndQuizStart() {
        let flow = LessonFlowModel(model: makeModel())
        #expect(flow.phase == .cards)
        #expect(flow.items.count == 5)
        #expect(flow.isFirstCard)
        flow.previousCard()
        #expect(flow.cardIndex == 0)
        flow.nextCard()
        flow.nextCard()
        #expect(flow.cardIndex == 2)
        flow.previousCard()
        #expect(flow.cardIndex == 1)
        flow.nextCard(); flow.nextCard(); flow.nextCard()
        #expect(flow.isLastCard)
        #expect(flow.phase == .cards)
        flow.nextCard()
        #expect(flow.phase == .quiz)
        #expect(flow.question != nil)
    }

    @Test func emptyBatchIsEmptyPhase() {
        let model = makeModel(items: 0)
        #expect(LessonFlowModel(model: model).phase == .empty)
    }

    @Test func everyCorrectAnswerPassesItsItem() throws {
        let model = makeModel()
        let flow = LessonFlowModel(model: model)
        for _ in flow.items { flow.nextCard() }
        var passed = 0
        while let question = flow.question {
            let outcome = flow.submit(Fixture.correctAnswer(to: question))
            #expect(outcome == .correct)
            passed += 1
            #expect(stage(model, flow.items.firstIndex { $0.id == question.itemID }!) == 1)
            flow.advance()
        }
        #expect(passed == 5)
        #expect(flow.phase == .finished)
        #expect(flow.isCompleted)
        #expect(flow.progress == 1)
        #expect((0..<5).allSatisfy { stage(model, $0) == 1 })
    }

    @Test func wrongAnswerRequeuesAndChangesNothing() throws {
        let model = makeModel()
        let flow = LessonFlowModel(model: model)
        for _ in flow.items { flow.nextCard() }
        let first = try #require(flow.question)
        let outcome = try #require(flow.submit(wrongAnswer(to: first)))
        if case .wrong = outcome {} else { Issue.record("expected wrong") }
        #expect((0..<5).allSatisfy { stage(model, $0) == 0 })
        flow.advance()
        #expect(flow.question?.itemID != first.itemID)
        // Answer the rest correctly; the wrong one comes back at the end.
        var seen: [String] = []
        while let question = flow.question {
            seen.append(question.itemID)
            _ = flow.submit(Fixture.correctAnswer(to: question))
            flow.advance()
        }
        #expect(seen.last == first.itemID)
        #expect(seen.count == 5)
        #expect(flow.phase == .finished)
    }

    @Test func earlyExitKeepsOnlyPassedItems() throws {
        let model = makeModel()
        let flow = LessonFlowModel(model: model)
        for _ in flow.items { flow.nextCard() }
        var passedIDs: [String] = []
        for _ in 0..<2 {
            let question = try #require(flow.question)
            _ = flow.submit(Fixture.correctAnswer(to: question))
            passedIDs.append(question.itemID)
            flow.advance()
        }
        let third = try #require(flow.question)
        _ = flow.submit(wrongAnswer(to: third))
        flow.end()
        #expect(flow.phase == .finished)
        #expect(!flow.isCompleted)
        for index in 0..<5 {
            let id = Fixture.itemID(level: 1, index: index)
            #expect(model.state(for: id)?.stage == (passedIDs.contains(id) ? 1 : 0))
        }
        #expect(model.lessonReadyCount == 3)
    }

    @Test func leavingDuringCardsChangesNothing() {
        let model = makeModel()
        let flow = LessonFlowModel(model: model)
        flow.nextCard()
        flow.end()
        #expect(model.lessonReadyCount == 5)
    }

    @Test func passedItemIsDueFourHoursAfterTheFullHour() throws {
        // R4.6: Fixture.date is at half past; the review is 4 h after the full hour before it.
        let model = makeModel()
        let flow = LessonFlowModel(model: model)
        for _ in flow.items { flow.nextCard() }
        let question = try #require(flow.question)
        _ = flow.submit(Fixture.correctAnswer(to: question))
        let state = try #require(model.state(for: question.itemID))
        let fullHour = Date(timeIntervalSince1970: (Fixture.date.timeIntervalSince1970 / 3600).rounded(.down) * 3600)
        #expect(state.stage == 1)
        #expect(state.startedAt == Fixture.date)
        #expect(state.nextReviewAt == fullHour.addingTimeInterval(4 * 3600))
    }

    @Test func wrongAnswerLeavesTheWholeStateUntouched() throws {
        // R4.8: no stage, no statistics, no dates.
        let model = makeModel()
        let flow = LessonFlowModel(model: model)
        for _ in flow.items { flow.nextCard() }
        let before = model.states
        let question = try #require(flow.question)
        _ = flow.submit(wrongAnswer(to: question))
        #expect(model.states == before)
    }

    @Test func batchIsTakenOnceWithTheBatchSize() throws {
        let model = makeModel(items: 8)
        let flow = LessonFlowModel(model: model)
        let batch = flow.items.map(\.id)
        #expect(batch == (0..<5).map { Fixture.itemID(level: 1, index: $0) })
        for _ in flow.items { flow.nextCard() }
        let question = try #require(flow.question)
        _ = flow.submit(Fixture.correctAnswer(to: question))
        // The model's next batch moved on; the running flow keeps its own.
        #expect(flow.items.map(\.id) == batch)
        #expect(model.lessonBatch().count == 5)
    }

    @Test func answersAfterTheJudgementAreRefused() throws {
        let model = makeModel()
        let flow = LessonFlowModel(model: model)
        for _ in flow.items { flow.nextCard() }
        let question = try #require(flow.question)
        #expect(flow.submit(Fixture.correctAnswer(to: question)) == .correct)
        #expect(flow.submit(Fixture.correctAnswer(to: question)) == nil)
        #expect(model.lessonReadyCount == 4)
    }

    @Test func lastQuestionStaysShownWhileClosing() throws {
        let flow = LessonFlowModel(model: makeModel(items: 1))
        flow.nextCard()
        let question = try #require(flow.question)
        _ = flow.submit(Fixture.correctAnswer(to: question))
        flow.advance()
        #expect(flow.phase == .finished)
        #expect(flow.question == nil)
        #expect(flow.shownQuestion?.id == question.id)
        #expect(flow.shownOutcome == .correct)
        // A late second continue or "X" changes nothing.
        flow.advance()
        flow.end()
        #expect(flow.phase == .finished)
        #expect(flow.shownQuestion?.id == question.id)
    }

    @Test func progressSpansCardsThenQuiz() throws {
        let flow = LessonFlowModel(model: makeModel())
        #expect(flow.progress == 0)
        flow.nextCard()
        #expect(abs(flow.progress - 0.1) < 1e-9)
        for _ in 1..<5 { flow.nextCard() }
        #expect(abs(flow.progress - 0.5) < 1e-9)
        let question = try #require(flow.question)
        _ = flow.submit(Fixture.correctAnswer(to: question))
        #expect(abs(flow.progress - 0.6) < 1e-9)
    }

    @Test func passedItemShowsStageChangeFromZeroToOne() throws {
        let model = makeModel(items: 2)
        let flow = LessonFlowModel(model: model)
        while flow.phase == .cards { flow.nextCard() }
        let first = try #require(flow.question)
        #expect(flow.stageChange == nil)
        #expect(flow.submit(wrongAnswer(to: first)) != nil)
        #expect(flow.stageChange == nil, "a wrong answer passes nothing")
        flow.advance()
        while let question = flow.question {
            _ = flow.submit(Fixture.correctAnswer(to: question))
            let saved = try #require(model.state(for: question.itemID))
            #expect(flow.stageChange == StageChange(from: 0, to: saved.stage), "shows the saved stage")
            flow.advance()
            if flow.phase == .quiz { #expect(flow.stageChange == nil, "cleared with the question") }
        }
        // The closing screen keeps the last feedback, change included.
        #expect(flow.phase == .finished)
        #expect(flow.shownOutcome == .correct)
        #expect(flow.stageChange == StageChange(from: 0, to: 1))
    }

    // MARK: "Immer schreiben" (R10.6)

    @Test func typedQuizTakesAWrongAnswerBack() throws {
        let model = makeModel()
        model.settings.alwaysWrite = true
        let flow = LessonFlowModel(model: model)
        for _ in flow.items { flow.nextCard() }
        let question = try #require(flow.question)
        #expect(question.mode == .typingGerman)
        #expect(!flow.canRetype)
        #expect(flow.submit(.text("ganz falsch")) == .wrong(diff: nil))
        #expect(model.state(for: question.itemID)?.stage == 0)

        // The setting "Nochmal tippen erlauben" decides (R5.11).
        model.settings.allowCorrection = false
        #expect(!flow.canRetype)
        flow.retype()
        #expect(model.state(for: question.itemID)?.stage == 0)

        model.settings.allowCorrection = true
        #expect(flow.canRetype)
        flow.retype()
        #expect(flow.outcome == nil)
        #expect(flow.question == question)
        #expect(flow.submit(.text("ganz falsch")) == .wrong(diff: nil))
        // The synonym explains the answer: it is stored and the word is passed (R7.9).
        #expect(flow.addSynonym("ganz falsch"))
        #expect(model.state(for: question.itemID)?.userSynonyms == ["ganz falsch"])
        #expect(flow.outcome == .correct)
        #expect(flow.stageChange == StageChange(from: 0, to: 1))
        #expect(model.state(for: question.itemID)?.stage == 1)
    }

    // MARK: - Words the learner already knows (R4.9)

    private func markingModel(items: Int) -> AppModel {
        let model = makeModel(items: items)
        model.settings.lessonBatchSize = 5
        return model
    }

    @Test func aKnownWordLeavesTheLessonAndTheNextOneJoins() {
        let model = markingModel(items: 12)
        let flow = LessonFlowModel(model: model)
        flow.nextCard()
        flow.mark(.good)
        #expect(flow.items.map(\.id) == [0, 2, 3, 4, 5].map { Fixture.itemID(level: 1, index: $0) })
        #expect(flow.cardIndex == 1)
        #expect(stage(model, 1) == 0, "saved with the next step, until then it can be taken back")
        flow.mark(.some)
        #expect(stage(model, 1) == 9)
        #expect(stage(model, 2) == 0)
        flow.nextCard()
        #expect(stage(model, 2) == 5)
        #expect(flow.marked == nil)
        #expect(flow.items.map(\.id) == [0, 3, 4, 5, 6].map { Fixture.itemID(level: 1, index: $0) })
        #expect(model.state(for: Fixture.itemID(level: 1, index: 2))?.nextReviewAt != nil)
    }

    @Test func undoPutsTheCardBack() {
        let model = markingModel(items: 12)
        let flow = LessonFlowModel(model: model)
        let before = flow.items
        flow.nextCard(); flow.nextCard()
        flow.mark(.good)
        flow.undoMark()
        #expect(flow.items == before)
        #expect(flow.cardIndex == 2)
        flow.nextCard()
        #expect(stage(model, 2) == 0)
    }

    @Test func leavingSavesTheLastMark() {
        let model = markingModel(items: 12)
        let flow = LessonFlowModel(model: model)
        flow.mark(.some)
        flow.end()
        #expect(stage(model, 0) == 5)
        #expect(stage(model, 1) == 0)
    }

    @Test func knowingEveryNewWordEndsTheLesson() {
        let model = markingModel(items: 3)
        let flow = LessonFlowModel(model: model)
        flow.nextCard(); flow.nextCard()
        flow.mark(.good)
        #expect(flow.cardIndex == 1, "no word is left to join, the card before is shown")
        flow.mark(.good)
        flow.mark(.good)
        #expect(flow.phase == .finished)
        #expect(flow.isCompleted)
        #expect((0..<3).allSatisfy { stage(model, $0) == 9 })
    }
}
