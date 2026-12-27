import KoreanCore

/// A not-counted wrong answer (R6.5, R6.6): the learner tries the same question again.
enum QuizRetry: Equatable {
    case wrongScript
    case otherItem(hint: String)
}

/// The local input of the question on screen, keyed by `Question.id`.
///
/// `QuestionView` stays in the tree for the whole quiz (so the keyboard stays up), so its input
/// cannot be reset by remounting. Instead every read goes through `current(for:)`: input stored
/// for an older question id is replaced by a fresh one, so a new question never shows a frame
/// of the previous question's text, tiles or retry message.
struct QuizInput: Equatable {
    let questionID: Int
    var text = ""
    var board: TileBoard
    /// The option tapped in multiple choice.
    var chosenID: String?
    var retry: QuizRetry?
    /// A judged (non-retry) outcome came back: no second submit for this question.
    private(set) var isJudged = false
    /// `onContinue` was called for this question (banner tap, "Weiter", return or speed mode): never again.
    private(set) var hasContinued = false

    init(question: Question) {
        questionID = question.id
        board = TileBoard(tiles: question.tiles)
    }

    /// `self` if it belongs to `question`, else a fresh input for it.
    func current(for question: Question) -> QuizInput {
        questionID == question.id ? self : QuizInput(question: question)
    }

    /// A typed answer that is not only whitespace.
    var canSubmitText: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    mutating func editText(_ newText: String) {
        guard newText != text else { return }
        text = newText
        retry = nil
    }

    mutating func toggleTile(_ id: Int) {
        board.toggle(id)
        retry = nil
    }

    /// Records what the flow's `submit` returned. A retry keeps the input (typed text, placed
    /// tiles) and shows its message; anything else locks the question.
    mutating func record(_ outcome: AnswerOutcome) {
        switch outcome {
        case .wrongScript:
            retry = .wrongScript
        case .otherItem(let hint):
            retry = .otherItem(hint: hint)
        case .correct, .correctWithTypo, .wrong:
            retry = nil
            isJudged = true
        }
    }

    /// True exactly once per question: guards `onContinue` against a second tap or return press.
    mutating func claimContinue() -> Bool {
        guard !hasContinued else { return false }
        hasContinued = true
        return true
    }

    /// Whether the return key goes on after the answer was judged (R5.5): only after a plainly
    /// correct one. Typo and wrong feedback wait for "Weiter", so they are read.
    static func returnKeyContinues(after outcome: AnswerOutcome?) -> Bool {
        outcome == .correct
    }

    /// "Als richtig werten" is offered only after a wrong **typed** answer and only when the flow
    /// allows it (R5.11), whatever `canCorrect` a caller passes.
    static func offersCorrection(question: Question, outcome: AnswerOutcome?, canCorrect: Bool) -> Bool {
        guard canCorrect, question.mode.isTyping, case .wrong = outcome else { return false }
        return true
    }
}
