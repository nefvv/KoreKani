import SwiftUI
import KoreanCore

/// The feedback after an answer, shared by lessons and reviews (T6.4).
///
/// - `.correct`: green, success haptics, continues by itself after 0.6 s, or 1.2 s with a stage
///   change (`QuestionView` runs the timer and calls `onContinue`) or on tap. With a `stageChange`
///   the banner shows the move (arrow + stage icon and name) below "Richtig!".
/// - `.correctWithTypo(matched:)`: green, "Kleiner Tippfehler – richtig: <matched>" (R6.2) and
///   "Weiter": no auto-continue, so the corrected spelling can be read.
/// - `.wrong(diff:)`: red, error haptics, the correct answer (Recall with the differing syllables
///   marked via `KoreanAnswerChecker.markDifferences`, R6.7), the Korean word and primary
///   meaning, "Weiter" (`onContinue`), and "Als richtig werten" (`onCorrect`) only when
///   `canCorrect` and the question was typed (R5.11, R5.6).
/// - `.wrongScript` / `.otherItem(hint:)` are retries, not feedback: `QuestionView` shows them
///   ("Achte auf die Frage: <label>", "Auch richtig – gesucht ist aber: <hint>", R6.5, R6.6).
/// Never color alone: icon and text as well (R11.5).
struct FeedbackView: View {
    let question: Question
    let outcome: AnswerOutcome
    let canCorrect: Bool
    let onContinue: () -> Void
    let onCorrect: () -> Void
    /// Set when this answer completed its item; shown below "Richtig!" (owner request).
    var stageChange: StageChange?

    @Environment(AppModel.self) private var model
    @Environment(\.pronouncer) private var pronouncer
    @ScaledMetric(relativeTo: .title) private var answerSize = 34

    var body: some View {
        // A VStack, not a Group: a Group would hand `onAppear` to the switched branch, which
        // appears anew when "Als richtig werten" turns `.wrong` into `.correct`. This way
        // auto-play runs once per answer: `QuestionView` inserts this view for each judged
        // outcome (except an answer that speed mode takes straight on) and removes it on `advance()`.
        VStack(spacing: 0) {
            switch outcome {
            case .correct:
                VStack(spacing: 8) {
                    correct
                    speakRow(showsWord: true)
                }
            case .correctWithTypo(let matched):
                typo(matched: matched)
            case .wrong(let diff):
                wrong(diff: diff)
            case .wrongScript, .otherItem:
                EmptyView()
            }
        }
        .onAppear {
            // Auto-play (R16.3): once when a judged feedback appears, and only after a Recall
            // question (a Meaning question already spoke its prompt); retries show nothing.
            guard Self.isJudged(outcome) else { return }
            PronunciationAutoPlay.speak(question.item, facet: question.facet, at: .feedback, enabled: model.settings.autoPlayAudio, with: pronouncer)
        }
    }

    private static func isJudged(_ outcome: AnswerOutcome) -> Bool {
        switch outcome {
        case .correct, .correctWithTypo, .wrong: true
        case .wrongScript, .otherItem: false
        }
    }

    /// The speaker button for the item's Korean word (R16.2), outside the banner (which is a
    /// button or one combined VoiceOver element). `showsWord`: where the banner does not already
    /// show the Korean word. Nothing without a Korean voice, so the feedback looks as before.
    @ViewBuilder private func speakRow(showsWord: Bool) -> some View {
        if pronouncer.isAvailable {
            HStack(spacing: 8) {
                if showsWord { KoreanText(question.item.korean, size: .body, weight: .semibold) }
                SpeakButton(text: question.item.korean)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var primaryMeaning: String { question.item.meaning(for: model.content.locale).primary }

    // MARK: Correct

    /// A tap anywhere continues at once; otherwise `QuestionView` continues by itself.
    private var correct: some View {
        Button(action: onContinue) {
            if let stageChange {
                stageBanner(stageChange) { Text("quiz.feedback.correct", tableName: "Quiz") }
            } else {
                banner(symbol: "checkmark.circle.fill", color: .green) {
                    Text("quiz.feedback.correct", tableName: "Quiz")
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("quiz.feedback.tapHint", tableName: "Quiz"))
    }

    private func typo(matched: String) -> some View {
        VStack(spacing: 12) {
            if let stageChange {
                stageBanner(stageChange) { Text("quiz.feedback.typo \(matched)", tableName: "Quiz") }
            } else {
                banner(symbol: "checkmark.circle.fill", color: .green) {
                    Text("quiz.feedback.typo \(matched)", tableName: "Quiz")
                }
            }
            speakRow(showsWord: true)
            Button(action: onContinue) { Text("common.next") }.primaryButtonStyle()
        }
    }

    /// Correct answer that completed its item: a first line "Richtig" (or the typo note) and a
    /// second line with the move. Up: green arrow.up in the stage's color; down or same: a gentle
    /// secondary style, no red (P5). Icon + name + arrow, never color alone.
    private func stageBanner<Head: View>(_ change: StageChange, @ViewBuilder head: () -> Head) -> some View {
        let stage = change.stage
        return banner(symbol: "checkmark.circle.fill", color: .green) {
            VStack(alignment: .leading, spacing: 8) {
                head()
                HStack(spacing: 8) {
                    Image(systemName: Self.arrowSymbol(change.direction))
                        .foregroundStyle(change.direction == .up ? Color.green : Color.secondary)
                    Image(systemName: stage.symbolName).foregroundStyle(stage.color)
                    Text(stage.displayName)
                }
                .font(.title3.weight(.semibold))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(QuizAnnouncer.stageChangeText(change)))
            }
        }
    }

    static func arrowSymbol(_ direction: StageChange.Direction) -> String {
        switch direction {
        case .up: "arrow.up.circle.fill"
        case .down: "arrow.down.circle.fill"
        case .same: "equal.circle.fill"
        }
    }

    // MARK: Wrong

    private func wrong(diff: [Int]?) -> some View {
        VStack(spacing: 12) {
            banner(symbol: "xmark.circle.fill", color: .red) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("quiz.feedback.wrong", tableName: "Quiz")
                    Text("quiz.feedback.answer", tableName: "Quiz")
                        .font(.subheadline.weight(.regular))
                        .foregroundStyle(.secondary)
                    correctAnswer(diff: diff)
                    if question.facet == .recall {
                        Text(primaryMeaning).font(.body.weight(.regular))
                    } else {
                        koreanAndMeaning
                    }
                }
            }
            speakRow(showsWord: false)
            VStack(spacing: 8) {
                Button(action: onContinue) { Text("common.next") }.primaryButtonStyle()
                if QuizInput.offersCorrection(question: question, outcome: outcome, canCorrect: canCorrect) {
                    Button(action: onCorrect) { Text("quiz.feedback.markCorrect", tableName: "Quiz") }
                        .secondaryButtonStyle()
                }
            }
        }
    }

    /// Recall: the Korean word, differing syllables red and underlined (R6.7), and for
    /// VoiceOver also named ("Abweichende Silben: …"), so the mark never rests on color alone.
    /// Meaning: the German primary meaning.
    @ViewBuilder private func correctAnswer(diff: [Int]?) -> some View {
        if question.facet == .recall {
            let korean = question.item.korean
            Text(markedKorean(diff: diff))
                .font(.system(size: answerSize, weight: .semibold))
                .lineLimit(korean.contains(" ") ? 2 : 1)
                .minimumScaleFactor(0.5)
                .accessibilityLabel(answerLabel(diff: diff))
        } else {
            Text(primaryMeaning).font(.title2.weight(.semibold))
        }
    }

    private var koreanAndMeaning: some View {
        HStack(spacing: 8) {
            KoreanText(question.item.korean, size: .body, weight: .semibold)
            Text(verbatim: "–")
            Text(primaryMeaning).font(.body.weight(.regular))
        }
    }

    private func answerLabel(diff: [Int]?) -> Text {
        let word = Text(AttributedString.korean(question.item.korean))
        guard let syllables = Self.differingSyllables(in: question.item.korean, diff: diff) else { return word }
        return Text("quiz.feedback.difflabel \(word) \(Text(AttributedString.korean(syllables)))", tableName: "Quiz")
    }

    /// The syllables of `korean` at the `diff` positions, joined by spaces; nil when none differ.
    static func differingSyllables(in korean: String, diff: [Int]?) -> String? {
        guard let diff, !diff.isEmpty else { return nil }
        let marked = KoreanAnswerChecker.markDifferences(in: korean, diff: diff).filter(\.differs)
        guard !marked.isEmpty else { return nil }
        return marked.map { String($0.character) }.joined(separator: " ")
    }

    private func markedKorean(diff: [Int]?) -> AttributedString {
        let korean = question.item.korean
        guard let diff, !diff.isEmpty else { return .korean(korean) }
        var result = AttributedString()
        for mark in KoreanAnswerChecker.markDifferences(in: korean, diff: diff) {
            var piece = AttributedString(String(mark.character))
            if mark.differs {
                piece.foregroundColor = .red
                piece.underlineStyle = .single
            }
            result += piece
        }
        result.languageIdentifier = "ko"
        return result
    }

    // MARK: Shared

    /// Tinted card: icon + text, so color is never the only signal.
    private func banner<Content: View>(symbol: String, color: Color, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(color)
                .accessibilityHidden(true)
            content()
                .font(.headline)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview("Correct") {
    FeedbackView(question: Question.previewMeaning, outcome: .correct, canCorrect: false, onContinue: {}, onCorrect: {})
        .padding().environment(AppModel.firstLaunch)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Correct, up to Keimling II") {
    FeedbackView(question: Question.previewMeaning, outcome: .correct, canCorrect: false, onContinue: {}, onCorrect: {}, stageChange: StageChange(from: 1, to: 2))
        .padding().environment(AppModel.firstLaunch)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Correct, down after a mistake") {
    FeedbackView(question: Question.previewMeaning, outcome: .correct, canCorrect: false, onContinue: {}, onCorrect: {}, stageChange: StageChange(from: 6, to: 5))
        .padding().environment(AppModel.firstLaunch)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Correct, unchanged at Keimling I") {
    FeedbackView(question: Question.previewMeaning, outcome: .correct, canCorrect: false, onContinue: {}, onCorrect: {}, stageChange: StageChange(from: 1, to: 1))
        .padding().environment(AppModel.firstLaunch)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Typo") {
    FeedbackView(question: Question.previewMeaning, outcome: .correctWithTypo(matched: "Wasser"), canCorrect: false, onContinue: {}, onCorrect: {})
        .padding().environment(AppModel.firstLaunch)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Wrong, multiple choice") {
    FeedbackView(question: Question.previewMeaning, outcome: .wrong(diff: nil), canCorrect: false, onContinue: {}, onCorrect: {})
        .padding().environment(AppModel.firstLaunch)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Wrong, typed German, can correct") {
    FeedbackView(question: Question.previewTypingGerman, outcome: .wrong(diff: nil), canCorrect: true, onContinue: {}, onCorrect: {})
        .padding().environment(AppModel.firstLaunch)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Wrong, typed Korean, syllable diff, can correct") {
    FeedbackView(question: Question.previewTypingKorean, outcome: .wrong(diff: [0]), canCorrect: true, onContinue: {}, onCorrect: {})
        .padding().environment(AppModel.firstLaunch)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Wrong, recall tiles, syllable diff") {
    FeedbackView(question: Question.previewRecall, outcome: .wrong(diff: [0]), canCorrect: false, onContinue: {}, onCorrect: {})
        .padding().environment(AppModel.firstLaunch)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}
#endif
