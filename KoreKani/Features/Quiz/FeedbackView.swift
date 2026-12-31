import SwiftUI
import UIKit
import KoreanCore

/// The feedback after an answer, shared by lessons and reviews (T6.4).
///
/// - `.correct`: green, the right chime and "Weiter" (R5.5); a tap on the banner continues too
///   (the return key is handled by `QuestionView`). With a `stageChange` the banner shows the
///   move (arrow + stage icon and name) below "Richtig!".
/// - `.correctWithTypo(matched:)`: green, "Kleiner Tippfehler – richtig: <matched>" (R6.2) and
///   "Weiter".
/// - `.wrong(diff:)`: red, the wrong tone, the correct answer (Recall with the differing syllables
///   marked via `KoreanAnswerChecker.markDifferences`, R6.7), the Korean word and primary
///   meaning, "Weiter" (`onContinue`), and "Nochmal tippen" (`onRetype`) only when
///   `canRetype` and the question was typed (R5.11, R5.6).
/// - `.wrongScript` / `.otherItem(hint:)` are retries, not feedback: `QuestionView` shows them
///   ("Achte auf die Frage: <label>", "Auch richtig – gesucht ist aber: <hint>", R6.5, R6.6).
/// Never color alone: icon and text as well (R11.5).
struct FeedbackView: View {
    let question: Question
    let outcome: AnswerOutcome
    let canRetype: Bool
    let onContinue: () -> Void
    let onRetype: () -> Void
    /// Stores an own synonym and says whether it was new (R7.9); nil: no button (placement test).
    var onAddSynonym: ((String) -> Bool)?
    /// What was typed for a meaning, as a first suggestion for the synonym.
    var typedMeaning = ""
    /// Set when this answer completed its item; shown below "Richtig!" (owner request).
    var stageChange: StageChange?

    @Environment(AppModel.self) private var model
    @Environment(\.pronouncer) private var pronouncer
    @Environment(\.theme) private var theme
    @Environment(\.koreanFont) private var koreanFont
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAddingSynonym = false
    @State private var newSynonym = ""
    @State private var synonymNote: SynonymNote?
    @ScaledMetric(relativeTo: .title) private var answerSize = 34
    @ScaledMetric(relativeTo: .title) private var sealSize = 64
    @ScaledMetric(relativeTo: .title) private var sealGlyphSize = 24

    var body: some View {
        // A VStack, not a Group: a Group would hand `onAppear` to the switched branch, which
        // appears anew when a new synonym turns `.wrong` into `.correct`. This way
        // auto-play runs once per answer: `QuestionView` inserts this view for each judged
        // outcome (except an answer that speed mode takes straight on) and removes it on `advance()`.
        VStack(spacing: 0) {
            switch outcome {
            case .correct:
                VStack(spacing: 8) {
                    correct
                    speakRow(showsWord: true)
                    exampleCard
                    Button(action: onContinue) { Text("common.next") }.primaryButtonStyle()
                        .padding(.top, 4)
                }
            case .correctWithTypo(let matched):
                typo(matched: matched)
            case .wrong(let diff):
                wrong(diff: diff)
            case .wrongScript, .otherItem:
                EmptyView()
            }
        }
        .alert(Text("quiz.synonym.title \(question.item.korean)", tableName: "Quiz"), isPresented: $isAddingSynonym) {
            TextField(text: $newSynonym) { Text("quiz.synonym.placeholder", tableName: "Quiz") }
            Button(role: .cancel) {} label: { Text("common.cancel") }
            Button(action: saveSynonym) { Text("quiz.synonym.save", tableName: "Quiz") }
        } message: {
            Text("quiz.synonym.message", tableName: "Quiz")
        }
        .task {
            // Auto-play (R16.3): once when a judged feedback appears, and only after a Recall
            // question (a Meaning question already spoke its prompt); retries show nothing.
            // It starts after the chime (R29.2); moving on cancels it.
            guard Self.isJudged(outcome) else { return }
            if let delay = QuizCues.delay(followsCue: true, sounds: model.settings.sounds) {
                try? await Task.sleep(for: delay)
                guard !Task.isCancelled else { return }
            }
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
    /// show the Korean word. Without a Korean voice only "Synonym" is left, at the end of the row (R7.9).
    @ViewBuilder private func speakRow(showsWord: Bool) -> some View {
        if pronouncer.isAvailable || onAddSynonym != nil {
            HStack(spacing: 8) {
                if pronouncer.isAvailable {
                    if showsWord { KoreanText(question.item.korean, size: .body, weight: .semibold) }
                    SpeakButton(text: question.item.korean)
                }
                Spacer(minLength: 0)
                if onAddSynonym != nil { synonymButton }
            }
        }
        if let synonymNote {
            Label {
                switch synonymNote {
                case .saved(let synonym): Text("quiz.synonym.saved \(synonym)", tableName: "Quiz")
                case .refused: Text("quiz.synonym.refused", tableName: "Quiz")
                }
            } icon: {
                Image(systemName: synonymNote.isSaved ? "checkmark.circle.fill" : "info.circle.fill")
                    .foregroundStyle(synonymNote.isSaved ? theme.success : theme.warning)
            }
            .font(.footnote)
            .foregroundStyle(theme.text)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("synonym-note")
        }
    }

    private var synonymButton: some View {
        Button {
            // Only a wrong answer is worth suggesting; a typo is already accepted.
            if case .wrong = outcome { newSynonym = typedMeaning } else { newSynonym = "" }
            isAddingSynonym = true
        } label: {
            Label { Text("quiz.synonym.button", tableName: "Quiz") } icon: { Image(systemName: "plus") }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.tint)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                // A solid pill: the row stands on the drawn picture of a pastel design (R22.7).
                .background(theme.surface, in: Capsule())
                .overlay { Capsule().strokeBorder(theme.border) }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("quiz.synonym.add", tableName: "Quiz"))
        .accessibilityIdentifier("add-synonym")
    }

    private func saveSynonym() {
        let text = newSynonym.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let onAddSynonym, !text.isEmpty else { return }
        let note = onAddSynonym(text) ? SynonymNote.saved(text) : .refused
        synonymNote = note
        AccessibilityNotification.Announcement(
            note.isSaved ? String(localized: "quiz.synonym.saved \(text)", table: "Quiz") : String(localized: "quiz.synonym.refused", table: "Quiz")
        ).post()
    }

    private enum SynonymNote: Equatable {
        case saved(String), refused

        var isSaved: Bool { self != .refused }
    }

    /// The word in use after a right answer (R5.13): its first example sentence, the word in bold.
    @ViewBuilder private var exampleCard: some View {
        // A gap question already shows its sentence above (R28).
        if let example = question.item.shownExamples.first(where: { $0.ko != question.cloze?.sentence }) {
            Card {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        KoreanText(
                            example.ko,
                            size: .body,
                            emphasized: ExampleHighlighter.range(of: question.item.korean, in: example.ko)
                        )
                        if let translation = example.translation[model.content.locale] {
                            Text(translation).font(.subheadline).foregroundStyle(theme.secondaryText)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("example-sentence")
                    Spacer(minLength: 0)
                    SpeakButton(text: example.ko)
                }
            }
        }
    }

    private var primaryMeaning: String { question.item.meaning(for: model.content.locale).primary }

    // MARK: Correct

    /// A tap on the banner continues, like "Weiter" below it.
    private var correct: some View {
        Button(action: onContinue) {
            correctBanner(change: stageChange) {
                // Two plain `Text` calls, not a ternary: Xcode's string extraction cannot follow a
                // ternary and files the keys into Localizable.xcstrings without a translation.
                if theme.id == .taegeuk {
                    Text("quiz.feedback.correctPlain", tableName: "Quiz")
                } else {
                    Text("quiz.feedback.correct", tableName: "Quiz")
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("quiz.feedback.tapHint", tableName: "Quiz"))
    }

    /// A typo is still right, but the learner should read the corrected spelling: warning tint.
    private func typo(matched: String) -> some View {
        VStack(spacing: 12) {
            banner(symbol: "checkmark.circle.fill", color: theme.warning) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("quiz.feedback.typo \(matched)", tableName: "Quiz")
                    if let stageChange { stageRow(stageChange) }
                }
            }
            speakRow(showsWord: true)
            exampleCard
            Button(action: onContinue) { Text("common.next") }.primaryButtonStyle()
        }
    }

    // MARK: Right-answer signature per design (R22.2)

    /// Garten: accent panel with the stage chip. Hanji: red seal stamp. Seoul bei Nacht: glowing
    /// "정답!". Pop: colour block with ink outline and hard shadow. Taegeuk: thin line with a check.
    /// The pastel designs: a plain bordered panel with a green check.
    @ViewBuilder private func correctBanner<Head: View>(change: StageChange?, @ViewBuilder head: () -> Head) -> some View {
        let body = VStack(alignment: .leading, spacing: 8) {
            head().font(.title3.weight(.bold))
            if let change { stageRow(change) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        switch theme.id {
        case .garten:
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "checkmark.circle.fill").font(.title2).accessibilityHidden(true)
                body
            }
            .foregroundStyle(theme.onAccent)
            .padding(16)
            .background(theme.accent, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .accessibilityElement(children: .combine)
        case .hanji:
            Card {
                HStack(spacing: 16) {
                    seal
                    body.foregroundStyle(theme.text)
                }
            }
            .accessibilityElement(children: .combine)
        case .nacht:
            Card {
                HStack(spacing: 16) {
                    glowWord
                    body.foregroundStyle(theme.text)
                }
            }
            .accessibilityElement(children: .combine)
        case .pop:
            let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "checkmark.circle.fill").font(.title2).accessibilityHidden(true)
                body
            }
            .foregroundStyle(theme.onHighlight)
            .padding(16)
            .background(theme.success, in: shape)
            .overlay(shape.strokeBorder(theme.border, lineWidth: 3))
            .background(shape.fill(theme.border).offset(x: 4, y: 4))
            .padding(.trailing, 4).padding(.bottom, 4)
            .accessibilityElement(children: .combine)
        case .bluete, .seoul, .jeju, .busan, .herbst, .winter, .boseong, .gyeongju:
            // A calm panel, not the accent colour: pink could be read as "wrong".
            let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(theme.success)
                    .accessibilityHidden(true)
                body
            }
            .foregroundStyle(theme.text)
            .padding(16)
            .background(theme.surface, in: shape)
            .overlay(shape.strokeBorder(theme.border, lineWidth: 1))
            .accessibilityElement(children: .combine)
        case .taegeuk:
            VStack(alignment: .leading, spacing: 10) {
                Rectangle().fill(theme.success).frame(height: 2).accessibilityHidden(true)
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "checkmark").font(.title3.weight(.bold)).foregroundStyle(theme.success)
                        .accessibilityHidden(true)
                    body.foregroundStyle(theme.text)
                }
            }
            .padding(.vertical, 8)
            .accessibilityElement(children: .combine)
        }
    }

    /// Hanji: a vermilion seal stamp, tilted about -6 degrees (a static tilt, so Reduce Motion needs
    /// nothing more). "정답" is Korean for "right answer" and a fixed word; VoiceOver says "Richtig".
    private var seal: some View {
        Text(AttributedString.korean(String(localized: "quiz.feedback.seal", table: "Quiz")))
            .hangulFont(koreanFont.font(size: sealGlyphSize, weight: .bold))
            .foregroundStyle(theme.background)
            .frame(width: sealSize, height: sealSize)
            .background(theme.error, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .rotationEffect(.degrees(-6))
            // "Richtig!" next to the seal already says it; hidden so VoiceOver does not repeat it.
            .accessibilityHidden(true)
    }

    /// Seoul bei Nacht: "정답!" with a glow in the accent colour.
    private var glowWord: some View {
        Text(AttributedString.korean(String(localized: "quiz.feedback.glow", table: "Quiz")))
            .hangulFont(koreanFont.font(size: sealGlyphSize, weight: .bold))
            .foregroundStyle(theme.highlight)
            .shadow(color: theme.accent, radius: 4)
            .shadow(color: theme.accent.opacity(0.8), radius: 12)
            .accessibilityHidden(true)
    }

    /// The move of a completed item: arrow + stage chip. Up: success arrow; down or same: a gentle
    /// secondary style, no red (P5). Icon + name + arrow, never color alone.
    private func stageRow(_ change: StageChange) -> some View {
        HStack(spacing: 8) {
            Image(systemName: Self.arrowSymbol(change.direction))
                .foregroundStyle(change.direction == .up ? theme.success : theme.secondaryText)
            StageChip(stage: change.stage)
        }
        .padding(.leading, 4)
        .background(theme.surface, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(QuizAnnouncer.stageChangeText(change)))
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
            banner(symbol: "xmark.circle.fill", color: theme.error) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("quiz.feedback.wrong", tableName: "Quiz")
                    Text("quiz.feedback.answer", tableName: "Quiz")
                        .font(.subheadline.weight(.regular))
                        .foregroundStyle(theme.text)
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
                if QuizInput.offersRetype(question: question, outcome: outcome, canRetype: canRetype) {
                    Button(action: onRetype) { Text("quiz.feedback.retype", tableName: "Quiz") }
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
                .hangulFont(koreanFont.font(size: answerSize, weight: .semibold))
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
                piece.foregroundColor = theme.error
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
                .foregroundStyle(theme.text)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .tintedBox(color.opacity(0.15), cornerRadius: 16)
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(color.opacity(0.6), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview("Correct") {
    FeedbackView(question: Question.previewMeaning, outcome: .correct, canRetype: false, onContinue: {}, onRetype: {})
        .padding().environment(AppModel.firstLaunch)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Correct, up to Keimling II") {
    FeedbackView(question: Question.previewMeaning, outcome: .correct, canRetype: false, onContinue: {}, onRetype: {}, stageChange: StageChange(from: 1, to: 2))
        .padding().environment(AppModel.firstLaunch)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Correct, down after a mistake") {
    FeedbackView(question: Question.previewMeaning, outcome: .correct, canRetype: false, onContinue: {}, onRetype: {}, stageChange: StageChange(from: 6, to: 5))
        .padding().environment(AppModel.firstLaunch)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Correct, unchanged at Keimling I") {
    FeedbackView(question: Question.previewMeaning, outcome: .correct, canRetype: false, onContinue: {}, onRetype: {}, stageChange: StageChange(from: 1, to: 1))
        .padding().environment(AppModel.firstLaunch)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Correct, Hanji") {
    FeedbackView(question: Question.previewMeaning, outcome: .correct, canRetype: false, onContinue: {}, onRetype: {}, stageChange: StageChange(from: 1, to: 2))
        .padding().environment(AppModel.firstLaunch)
        .environment(\.theme, .hanji)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Correct, Seoul bei Nacht") {
    FeedbackView(question: Question.previewMeaning, outcome: .correct, canRetype: false, onContinue: {}, onRetype: {}, stageChange: StageChange(from: 1, to: 2))
        .padding().background(AppTheme.nacht.background).environment(AppModel.firstLaunch)
        .environment(\.theme, .nacht)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Correct, Pop") {
    FeedbackView(question: Question.previewMeaning, outcome: .correct, canRetype: false, onContinue: {}, onRetype: {})
        .padding().environment(AppModel.firstLaunch)
        .environment(\.theme, .pop)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Correct, Taegeuk") {
    FeedbackView(question: Question.previewMeaning, outcome: .correct, canRetype: false, onContinue: {}, onRetype: {})
        .padding().environment(AppModel.firstLaunch)
        .environment(\.theme, .taegeuk)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Correct, Kirschblüte") {
    FeedbackView(question: Question.previewMeaning, outcome: .correct, canRetype: false, onContinue: {}, onRetype: {}, stageChange: StageChange(from: 1, to: 2))
        .padding().environment(AppModel.firstLaunch)
        .environment(\.theme, .bluete)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Typo") {
    FeedbackView(question: Question.previewMeaning, outcome: .correctWithTypo(matched: "Wasser"), canRetype: false, onContinue: {}, onRetype: {})
        .padding().environment(AppModel.firstLaunch)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Wrong, multiple choice") {
    FeedbackView(question: Question.previewMeaning, outcome: .wrong(diff: nil), canRetype: false, onContinue: {}, onRetype: {})
        .padding().environment(AppModel.firstLaunch)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Wrong, typed German, can correct") {
    FeedbackView(question: Question.previewTypingGerman, outcome: .wrong(diff: nil), canRetype: true, onContinue: {}, onRetype: {})
        .padding().environment(AppModel.firstLaunch)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Wrong, typed Korean, syllable diff, can correct") {
    FeedbackView(question: Question.previewTypingKorean, outcome: .wrong(diff: [0]), canRetype: true, onContinue: {}, onRetype: {})
        .padding().environment(AppModel.firstLaunch)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Wrong, recall tiles, syllable diff") {
    FeedbackView(question: Question.previewRecall, outcome: .wrong(diff: [0]), canRetype: false, onContinue: {}, onRetype: {})
        .padding().environment(AppModel.firstLaunch)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}
#endif
