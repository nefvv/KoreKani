import Testing
import Foundation
@testable import KoreanCore

@Suite struct QuizTypesTests {
    @Test(arguments: [
        (AnswerOutcome.correct, true, false),
        (.correctWithTypo(matched: "Milch"), true, false),
        (.wrong(diff: nil), false, false),
        (.wrong(diff: [0]), false, false),
        (.wrongScript, false, true),
        (.otherItem(hint: "ich (höflich)"), false, true),
    ])
    func outcomeClassification(outcome: AnswerOutcome, isCorrect: Bool, isRetry: Bool) {
        #expect(outcome.isCorrect == isCorrect)
        #expect(outcome.isRetry == isRetry)
    }

    @Test(arguments: [
        (AnswerMode.multipleChoice, false),
        (.syllableTiles, false),
        (.typingGerman, true),
        (.typingKorean, true),
    ])
    func onlyTypingModesAreTyping(mode: AnswerMode, isTyping: Bool) {
        #expect(mode.isTyping == isTyping)
    }

    @Test(arguments: [
        (1, 0, 2), (8, 0, 9), (1, 1, 1), (3, 1, 2), (4, 3, 2),
        (5, 1, 3), (6, 2, 4), (8, 4, 4), (5, 5, 1),
    ])
    func itemResultStageAfterFollowsSRSTable(stage: Int, wrong: Int, expected: Int) {
        let result = ItemResult(itemID: "w.mul", stageBefore: stage, incorrectAnswers: wrong)
        #expect(result.stageAfter == expected)
        #expect(result.isCorrect == (wrong == 0))
    }

    @Test func itemResultIsIdentifiedByItemID() {
        #expect(ItemResult(itemID: "w.mul", stageBefore: 2, incorrectAnswers: 0).id == "w.mul")
    }

    @Test func questionExposesItemIDAndDefaultsToNoOptionsOrTiles() {
        let item = TestSupport.word("w.mul", "물", "Wasser")
        let question = Question(id: 7, item: item, facet: .meaning, mode: .typingGerman, prompt: "물")
        #expect(question.itemID == "w.mul")
        #expect(question.options.isEmpty)
        #expect(question.tiles.isEmpty)
    }

    @Test func submissionsDefaultToNoCompletion() {
        #expect(Submission(outcome: .correct).completed == nil)
        #expect(LessonSubmission(outcome: .correct).passedItemID == nil)
    }
}
