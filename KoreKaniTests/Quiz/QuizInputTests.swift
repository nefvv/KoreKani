import Testing
import KoreanCore
@testable import KoreKani

@MainActor
@Suite("QuizInputTests")
struct QuizInputTests {
    private let content = Fixture.content(itemsPerLevel: [3])

    private func question(id: Int, mode: AnswerMode, tiles: [Tile] = []) -> Question {
        let item = content.allItems[0]
        let facet: Facet = mode == .typingGerman || mode == .multipleChoice ? .meaning : .recall
        return Question(id: id, item: item, facet: facet, mode: mode, prompt: item.korean, tiles: tiles)
    }

    @Test func newQuestionIDStartsWithEmptyInput() {
        let first = question(id: 1, mode: .syllableTiles, tiles: [Tile(id: 0, syllable: "물"), Tile(id: 1, syllable: "나")])
        var input = QuizInput(question: first)
        input.editText("Wasser")
        input.toggleTile(1)
        input.chosenID = "x"
        input.record(.wrongScript)

        #expect(input.current(for: first) == input)

        let next = question(id: 2, mode: .syllableTiles, tiles: [Tile(id: 0, syllable: "바")])
        let fresh = input.current(for: next)
        #expect(fresh.questionID == 2)
        #expect(fresh.text.isEmpty)
        #expect(fresh.board.placedIDs.isEmpty && fresh.board.tiles.map(\.syllable) == ["바"])
        #expect(fresh.chosenID == nil && fresh.retry == nil && !fresh.isJudged && !fresh.hasContinued)
    }

    @Test func retryKeepsInputAndAllowsAnotherSubmit() {
        var input = QuizInput(question: question(id: 1, mode: .typingKorean))
        input.editText("mul")
        input.record(.wrongScript)
        #expect(input.retry == .wrongScript)
        #expect(input.text == "mul")
        #expect(!input.isJudged)

        input.record(.otherItem(hint: "ich"))
        #expect(input.retry == .otherItem(hint: "ich"))
        #expect(!input.isJudged)
    }

    @Test func editingClearsTheRetryMessage() {
        var input = QuizInput(question: question(id: 1, mode: .syllableTiles, tiles: [Tile(id: 0, syllable: "나")]))
        input.record(.otherItem(hint: "ich"))
        input.toggleTile(0)
        #expect(input.retry == nil)

        input.record(.wrongScript)
        input.editText("")
        #expect(input.retry == .wrongScript, "an unchanged text is no edit")
        input.editText("물")
        #expect(input.retry == nil)
    }

    @Test(arguments: [AnswerOutcome.correct, .correctWithTypo(matched: "Wasser"), .wrong(diff: nil)])
    func judgedOutcomeLocksTheQuestion(outcome: AnswerOutcome) {
        var input = QuizInput(question: question(id: 1, mode: .typingGerman))
        input.record(.wrongScript)
        input.record(outcome)
        #expect(input.isJudged)
        #expect(input.retry == nil)
    }

    @Test func continueIsClaimedOncePerQuestion() {
        let first = question(id: 1, mode: .multipleChoice)
        var input = QuizInput(question: first)
        let firstClaim = input.claimContinue()
        let secondClaim = input.claimContinue()
        #expect(firstClaim)
        #expect(!secondClaim, "a tap after the timer (or the other way round) must not advance twice")

        var next = input.current(for: question(id: 2, mode: .multipleChoice))
        let nextClaim = next.claimContinue()
        #expect(nextClaim)
    }

    @Test func whitespaceIsNoAnswer() {
        var input = QuizInput(question: question(id: 1, mode: .typingGerman))
        #expect(!input.canSubmitText)
        input.editText("  \n ")
        #expect(!input.canSubmitText)
        input.editText(" Wasser ")
        #expect(input.canSubmitText)
    }

    @Test func correctionOnlyAfterWrongTypedAnswers() {
        for mode in AnswerMode.allCases {
            let q = question(id: 1, mode: mode)
            #expect(QuizInput.offersCorrection(question: q, outcome: .wrong(diff: nil), canCorrect: true) == mode.isTyping)
            #expect(!QuizInput.offersCorrection(question: q, outcome: .wrong(diff: nil), canCorrect: false))
            #expect(!QuizInput.offersCorrection(question: q, outcome: .correct, canCorrect: true))
            #expect(!QuizInput.offersCorrection(question: q, outcome: nil, canCorrect: true))
        }
    }

    @Test func differingSyllablesForVoiceOver() {
        #expect(FeedbackView.differingSyllables(in: "바나나", diff: [0, 2]) == "바 나")
        #expect(FeedbackView.differingSyllables(in: "안녕 하세요", diff: [2]) == "하", "spaces are no positions")
        #expect(FeedbackView.differingSyllables(in: "물", diff: []) == nil)
        #expect(FeedbackView.differingSyllables(in: "물", diff: nil) == nil)
    }

    /// R5.5: the return key goes on only after a plainly correct answer.
    @Test func returnKeyContinuesOnlyAfterACorrectAnswer() {
        #expect(QuizInput.returnKeyContinues(after: .correct))
        for outcome: AnswerOutcome? in [nil, .correctWithTypo(matched: "Wasser"), .wrong(diff: nil), .wrongScript] {
            #expect(!QuizInput.returnKeyContinues(after: outcome))
        }
    }
}
