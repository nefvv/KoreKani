import SwiftUI
import KoreanCore

/// One question, shared by lessons and reviews (T6.4). Holds no session logic: the flow owns
/// the `LessonQuiz` / `ReviewSession` and passes its state in. This signature is fixed: the
/// Lessons and Reviews flows are written against it.
///
/// **Inputs**
/// - `question`: `session.current`. `question.mode` selects the answer area:
///   `.multipleChoice` (options → `submit(.choice(itemID:))`), `.syllableTiles` (tap a tile to
///   place it, tap a placed tile to remove it, "Prüfen" → `submit(.text(TileGenerator.answer(from:)))`),
///   `.typingGerman` / `.typingKorean` (`AnswerTextField` with `question.facet`, return key and
///   "Prüfen" → `submit(.text(…))`; `KeyboardSwitchHint` when `keyboardFits` is false).
/// - `outcome`: `session.lastOutcome`: nil while asking, else `.correct`, `.correctWithTypo` or
///   `.wrong`, which show `FeedbackView`. (Retries never appear here, see `submit`.)
/// - `canCorrect`: the flow passes `session.canCorrectLast && model.allowCorrection` (reviews)
///   or `false` (lesson quiz) (R5.11).
///
/// **Callbacks**
/// - `submit`: the flow calls `session.submit(answer)`, saves `completed` / `passedItemID` right
///   away, and returns the submission's outcome (nil when the session refused it). A returned
///   `.wrongScript` / `.otherItem(hint:)` is a retry (R6.5, R6.6): the session stays in
///   `asking` with the same question, and this view shakes (`retryShake`) and shows
///   "Achte auf die Frage: <label>" / "Auch richtig – gesucht ist aber: <hint>", keeping the
///   typed text. Retries are local state of this view.
/// - `onContinue`: the flow calls `session.advance()`. This view calls it on "Weiter" and also
///   **by itself** about 0.6 s after a correct answer (R5.5) – the flows run no timer.
/// - `onCorrect`: "Als richtig werten"; the flow calls `session.correctLast()` and saves its
///   `completed`.
///
/// **Identity:** flows keep one `QuestionView` in the tree for the whole quiz and must not
/// apply `.id(question.id)`: the `AnswerTextField` stays first responder from one typing
/// question to the next (design §8). This view resets its own input when `question.id` changes.
///
/// Also shows the facet band (`FacetBadge`, facet color), the prompt (`KoreanText` for Meaning,
/// text for Recall), haptics (`.sensoryFeedback`), and the one-time keyboard hint of R10.2
/// (`model.showsKeyboardHint(for:)`, then `model.markKeyboardHintShown()`). Reads the content
/// locale from `model.content.locale`. Covers R5.4–R5.6, R6.2, R6.5–R6.7, R10.2–R10.4, R11.5.
struct QuestionView: View {
    let question: Question
    let outcome: AnswerOutcome?
    let canCorrect: Bool
    let submit: (Answer) -> AnswerOutcome?
    let onContinue: () -> Void
    let onCorrect: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            FacetBadge(facet: question.facet)
            if question.facet == .meaning {
                KoreanText(question.prompt)
            } else {
                Text(question.prompt).font(.largeTitle.weight(.semibold))
            }
            if let outcome {
                FeedbackView(question: question, outcome: outcome, canCorrect: canCorrect, onContinue: onContinue, onCorrect: onCorrect)
            }
        }
        .padding()
    }
}

#if DEBUG
#Preview("Meaning, multiple choice") {
    QuestionView(question: Question.previewMeaning, outcome: nil, canCorrect: false, submit: { _ in nil }, onContinue: {}, onCorrect: {})
        .environment(AppModel.firstLaunch)
}
#endif
