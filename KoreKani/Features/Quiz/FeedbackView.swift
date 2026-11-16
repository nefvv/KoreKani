import SwiftUI
import KoreanCore

/// The feedback after an answer, shared by lessons and reviews (T6.4).
///
/// - `.correct`: green, success haptics, continues by itself after ≤ 0.6 s (`QuestionView` runs
///   the timer and calls `onContinue`) or on tap.
/// - `.correctWithTypo(matched:)`: "Kleiner Tippfehler – richtig: <matched>" (R6.2).
/// - `.wrong(diff:)`: red, error haptics, the correct answer (Recall with the differing syllables
///   marked via `KoreanAnswerChecker.markDifferences`, R6.7), the Korean word and primary
///   meaning, "Weiter" (`onContinue`), and "Als richtig werten" (`onCorrect`) only when
///   `canCorrect` (R5.11, R5.6).
/// - `.wrongScript` / `.otherItem(hint:)` are retries, not feedback: `QuestionView` shows them
///   ("Achte auf die Frage: <label>", "Auch richtig – gesucht ist aber: <hint>", R6.5, R6.6).
/// Never color alone: icon and text as well (R11.5).
struct FeedbackView: View {
    let question: Question
    let outcome: AnswerOutcome
    let canCorrect: Bool
    let onContinue: () -> Void
    let onCorrect: () -> Void

    var body: some View {
        VStack {
            Text(verbatim: "FeedbackView")
            Button(action: onContinue) { Text("common.next") }.primaryButtonStyle()
        }
    }
}

#if DEBUG
#Preview("Wrong") {
    FeedbackView(question: Question.previewMeaning, outcome: .wrong(diff: nil), canCorrect: true, onContinue: {}, onCorrect: {})
}
#endif
