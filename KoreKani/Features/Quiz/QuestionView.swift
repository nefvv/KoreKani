import SwiftUI
import KoreanCore

/// One question, shared by lessons and reviews (T6.4). Holds no session logic: the flow owns
/// the `LessonQuiz` / `ReviewSession` and passes its state in. This signature is fixed: the
/// Lessons and Reviews flows are written against it.
///
/// **Inputs**
/// - `question`: `session.current`. `question.mode` selects the answer area:
///   `.multipleChoice` (tapping an option → `submit(.choice(itemID:))` at once),
///   `.syllableTiles` (tap a tile to place it, tap a placed tile to remove it, "Prüfen" →
///   `submit(.text(TileGenerator.answer(from:)))`; a one-syllable word works the same way with
///   4 tiles to pick from), `.typingGerman` / `.typingKorean` (`AnswerTextField` with
///   `question.facet`, return key and "Prüfen" → `submit(.text(…))`, never with empty or
///   whitespace-only text; `KeyboardSwitchHint` when `keyboardFits` is false).
/// - `outcome`: `session.lastOutcome`: nil while asking, else `.correct`, `.correctWithTypo` or
///   `.wrong`, which show `FeedbackView`. (Retries never appear here, see `submit`.)
/// - `canRetype`: the flow passes `session.canRetypeLast && model.allowCorrection` (reviews)
///   or `false` (lesson quiz) (R5.11). "Nochmal tippen" additionally appears only after a
///   `.wrong` outcome on a typing question, whatever is passed.
///
/// **Callbacks**
/// - `submit`: the flow calls `session.submit(answer)`, saves `completed` / `passedItemID` right
///   away, and returns the submission's outcome (nil when the session refused it). A returned
///   `.wrongScript` / `.otherItem(hint:)` is a retry (R6.5, R6.6): the session stays in
///   `asking` with the same question, and this view shakes (`retryShake`) and shows
///   "Achte auf die Frage: <label>" / "Auch richtig – gesucht ist aber: <hint>", keeping the
///   typed text or placed tiles. Retries are local state of this view. After a judged outcome
///   this view calls `submit` no more for that question id.
/// - `onContinue`: the flow calls `session.advance()`. Called at most once per question id:
///   on "Weiter", on a tap on the correct banner, on the return key after `.correct` while the
///   answer field has the keyboard (R5.5), or by itself in speed mode only (below). There is no
///   timer. When a new synonym (R7.9) turns the outcome `.correct`, it waits the same way.
///   One return press either submits or continues, never both.
/// - `onRetype`: "Nochmal tippen"; the flow calls `session.retypeLast()`: the same question (same id)
///   is asked again, and this view empties its field.
/// - `onAddSynonym`: stores an own synonym (R7.9) and returns whether it was new; the outcome may turn
///   from `.wrong` to `.correct`. Nil (placement test): no button.
///
/// **Stage change (optional, default nil):** `stageChange` is set by the flow when the answer
/// just judged completed its item (lesson pass 0 → 1, review result `stageBefore` → `stageAfter`,
/// also after a new synonym). A correct or typo-correct feedback then shows the move
/// ("↑ Keimling II") below "Richtig!".
/// The flow clears it when the question changes (`advance()`).
///
/// **Speed mode (R18):** with `model.settings.speedMode` on when the answer is submitted, a plainly
/// correct answer (not a typo, not one a new synonym accepted) shows no feedback: `onContinue` is called
/// as soon as the outcome arrives, and `QuizSpeedToast` shows over the next question for ~1.5 s
/// (the overlay lives here, so it survives the question change).
/// `speedNoticeShowsStage` is false for the lesson quiz, whose notice is always plain.
///
/// **Auto-play (R16.3):** a Meaning question speaks its Korean prompt when it appears (also a
/// requeued one); Recall feedback speaks in `FeedbackView`.
///
/// **Listening questions (R25):** with `question.isListening` the header shows `ListeningPrompt`
/// instead of the word, and the word is spoken whatever the auto-play setting says. The word
/// appears after the answer or with "Wort zeigen".
///
/// **Identity:** flows keep one `QuestionView` in the tree for the whole quiz and must not
/// apply `.id(question.id)`: the `AnswerTextField` stays first responder from one typing
/// question to the next (design §8). This view keys its own input by `question.id`, so a new id
/// (also a requeued question) starts with empty input.
///
/// Also shows the facet band (`FacetBadge` on the facet color, R5.4), the prompt (`KoreanText`
/// for Meaning, text for Recall), sounds and haptics (`feedbackPlayer`, one cue per answer, R29), VoiceOver announcements of new
/// questions, retries and feedback, and the one-time keyboard hint of R10.2
/// (`model.showsKeyboardHint(for:)`, then `model.markKeyboardHintShown()`). Reads the content
/// locale from `model.content.locale`. Covers R5.4–R5.6, R6.2, R6.5–R6.7, R10.2–R10.4, R11.5.
struct QuestionView: View {
    let question: Question
    let outcome: AnswerOutcome?
    let canRetype: Bool
    let submit: (Answer) -> AnswerOutcome?
    let onContinue: () -> Void
    let onRetype: () -> Void
    let onAddSynonym: ((String) -> Bool)?
    let stageChange: StageChange?
    let speedNoticeShowsStage: Bool

    @Environment(AppModel.self) private var model
    @Environment(\.pronouncer) private var pronouncer
    @Environment(\.feedbackPlayer) private var feedbackPlayer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.theme) private var theme

    /// Read through `input`, never directly: it may still belong to the previous question.
    @State private var stored: QuizInput
    /// Monotonic across questions: a reset would itself trigger the shake and the haptic.
    @State private var retryCount = 0
    /// The question the one-time keyboard hint is shown for (R10.2).
    @State private var hintQuestionID: Int?
    /// The listening question whose word the learner asked to see.
    @State private var shownWordID: Int?
    /// The speed-mode notice on screen; `id` restarts its hide timer when a new one replaces it.
    @State private var toast: Toast?
    @State private var toastCount = 0
    /// The question whose plainly correct answer goes on at once (R18.2), set in `send`.
    @State private var speedQuestionID: Int?
    /// A speed-mode chime has just started: the next prompt is spoken after it (R29.2).
    @State private var followsCue = false
    /// Spoken together with the next question's announcement.
    @State private var pendingNoticeText: AttributedString?

    private struct Toast: Equatable {
        let id: Int
        let notice: QuizSpeedNotice
    }

    private static let feedbackAnchor = "feedbackAnchor"

    init(
        question: Question,
        outcome: AnswerOutcome?,
        canRetype: Bool,
        submit: @escaping (Answer) -> AnswerOutcome?,
        onContinue: @escaping () -> Void,
        onRetype: @escaping () -> Void,
        onAddSynonym: ((String) -> Bool)? = nil,
        stageChange: StageChange? = nil,
        speedNoticeShowsStage: Bool = true
    ) {
        self.question = question
        self.outcome = outcome
        self.canRetype = canRetype
        self.submit = submit
        self.onContinue = onContinue
        self.onRetype = onRetype
        self.onAddSynonym = onAddSynonym
        self.stageChange = stageChange
        self.speedNoticeShowsStage = speedNoticeShowsStage
        _stored = State(initialValue: QuizInput(question: question))
    }

    private var input: QuizInput { stored.current(for: question) }

    private var isAnswered: Bool { outcome != nil || input.isJudged }

    /// Speed mode takes this answer straight to the next question: its feedback is never inserted
    /// (not even for one update, where its auto-play would speak a Recall answer over the next
    /// question). Also true while the lesson flow closes on such an answer.
    private var continuesAtOnce: Bool { speedQuestionID == question.id && outcome == .correct }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 16) {
                    header
                    answerArea
                    if let retry = input.retry, outcome == nil {
                        retryMessage(retry)
                    }
                    if hintQuestionID == question.id {
                        keyboardHint
                    }
                    if let outcome, !continuesAtOnce {
                        FeedbackView(
                            question: question, outcome: outcome, canRetype: canRetype, onContinue: continueOnce, onRetype: retype,
                            onAddSynonym: onAddSynonym, typedMeaning: question.mode == .typingGerman ? input.text : "", stageChange: stageChange
                        )
                            .id(Self.feedbackAnchor)
                    }
                }
                .padding()
            }
            .scrollBounceBehavior(.basedOnSize)
            .onChange(of: outcome) { _, new in
                guard let new else { return }
                // Also a new synonym: `.wrong` turning `.correct` chimes.
                if let cue = QuizCues.cue(for: new) { feedbackPlayer.play(cue) }
                if continuesAtOnce {
                    // `stageChange` is the flow's value for this answer by now (set in `submit`).
                    showToast(QuizSpeedNotice(stageChange: stageChange, showsStage: speedNoticeShowsStage))
                    followsCue = true
                    continueOnce()
                    return
                }
                // With the keyboard up the feedback can sit below the fold; "Weiter" must be visible.
                proxy.scrollTo(Self.feedbackAnchor, anchor: .bottom)
                QuizAnnouncer.feedback(new, question: question, locale: model.content.locale, stageChange: stageChange)
            }
        }
        .overlay(alignment: .top) {
            if let toast {
                QuizSpeedToast(notice: toast.notice)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                    .allowsHitTesting(false)
            }
        }
        .task(id: toast?.id) {
            guard toast != nil else { return }
            try? await Task.sleep(for: QuizSpeedMode.noticeDuration)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) { toast = nil }
            pendingNoticeText = nil
        }
        .onAppear(perform: readKeyboardHint)
        .onChange(of: question.id) {
            readKeyboardHint()
            QuizAnnouncer.question(question, hidesWord: hidesWord, prefix: pendingNoticeText)
            pendingNoticeText = nil
        }
        // Auto-play (R16.3): the Korean prompt of a Meaning question, once per question id.
        // Cancelled when the question changes before a chime is over.
        .task(id: question.id) {
            let delay = QuizCues.delay(followsCue: followsCue, sounds: model.settings.sounds)
            followsCue = false
            if let delay {
                try? await Task.sleep(for: delay)
                guard !Task.isCancelled else { return }
            }
            let enabled = question.isListening || model.settings.autoPlayAudio
            PronunciationAutoPlay.speak(question.item, facet: question.facet, at: .prompt, enabled: enabled, with: pronouncer)
        }
    }

    /// A listening question that is still to be answered by ear.
    private var hidesWord: Bool {
        question.isListening && shownWordID != question.id && !isAnswered && pronouncer.isAvailable
    }

    // MARK: Parts

    /// The facet band: label and icon on the facet's color across the full width (R5.4).
    private var header: some View {
        VStack(spacing: question.cloze == nil ? 12 : 8) {
            FacetBadge(facet: question.facet)
                .accessibilityAddTraits(.isHeader)
            if let cloze = question.cloze {
                // Smaller than usual: it has to fit above the keyboard.
                ClozePrompt(cloze: cloze, isFilled: isAnswered)
                Text(question.prompt)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(theme.text)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("question-prompt")
            } else if question.isListening, pronouncer.isAvailable {
                ListeningPrompt(korean: question.prompt, showsWord: !hidesWord) { shownWordID = question.id }
            } else {
                prompt
                    .accessibilityIdentifier("question-prompt")
            }
        }
        .padding(.vertical, question.cloze == nil ? 20 : 12)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .tintedBox(theme.facetColor(question.facet).opacity(0.12), cornerRadius: 20)
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(theme.facetColor(question.facet).opacity(0.35), lineWidth: 1))
    }

    @ViewBuilder private var prompt: some View {
        if question.facet == .meaning {
            KoreanText(question.prompt)
        } else {
            Text(question.prompt)
                .font(.largeTitle.weight(.semibold))
                .foregroundStyle(theme.text)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.5)
        }
    }

    @ViewBuilder private var answerArea: some View {
        switch question.mode {
        case .multipleChoice:
            MultipleChoiceView(question: question, chosenID: input.chosenID, isAnswered: isAnswered) { option in
                update { $0.chosenID = option.itemID }
                send(.choice(itemID: option.itemID))
            }
        case .syllableTiles:
            SyllableTilesView(
                board: input.board,
                isAnswered: isAnswered,
                shake: retryCount,
                onToggle: { id in update { $0.toggleTile(id) } },
                onSubmit: { send(.text(input.board.answer)) }
            )
        case .typingGerman, .typingKorean:
            // One branch for both typing modes: the field keeps its identity (and the keyboard)
            // when Meaning and Recall typing questions alternate.
            VStack(spacing: 12) {
                TypingView(
                    text: Binding(get: { input.text }, set: { new in update { $0.editText(new) } }),
                    facet: question.facet,
                    locale: model.content.locale,
                    isAnswered: isAnswered,
                    shake: retryCount,
                    onSubmit: returnPressed
                )
                if !isAnswered {
                    Button(action: submitText) { Text("common.check") }
                        .primaryButtonStyle()
                        .disabled(!input.canSubmitText)
                }
            }
        }
    }

    private func retryMessage(_ retry: QuizRetry) -> some View {
        Label {
            switch retry {
            case .wrongScript:
                Text("quiz.retry.wrongscript \(String(localized: question.facet.label))", tableName: "Quiz")
            case .otherItem(let hint):
                Text("quiz.retry.otheritem \(hint)", tableName: "Quiz")
            }
        } icon: {
            Image(systemName: "arrow.uturn.backward.circle.fill").foregroundStyle(theme.warning)
        }
        .font(.callout.weight(.semibold))
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// One-time explanation of how to add the Korean keyboard (R10.2).
    private var keyboardHint: some View {
        Label {
            Text("quiz.keyboardhint", tableName: "Quiz")
        } icon: {
            Image(systemName: "keyboard").foregroundStyle(theme.secondaryText)
        }
        .font(.footnote)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(theme.border, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    // MARK: Actions

    private func update(_ change: (inout QuizInput) -> Void) {
        var next = input
        change(&next)
        stored = next
    }

    private func submitText() {
        guard input.canSubmitText else { return }
        send(.text(input.text))
    }

    /// The return key of the answer field: checks the text, or continues after a correct answer.
    /// Decided in one place from the current state, so one press never does both.
    private func returnPressed() {
        if !isAnswered {
            submitText()
        } else if QuizInput.returnKeyContinues(after: outcome) {
            continueOnce()
        }
    }

    private func send(_ answer: Answer) {
        guard !isAnswered, let result = submit(answer) else { return }
        if QuizSpeedMode.continuesAtOnce(enabled: model.settings.speedMode, answered: result) {
            speedQuestionID = question.id
        }
        update { $0.record(result) }
        if result.isRetry, let retry = input.retry {
            retryCount += 1
            feedbackPlayer.play(.retry)
            QuizAnnouncer.retry(retry, facet: question.facet)
        }
    }

    private func showToast(_ notice: QuizSpeedNotice) {
        toastCount += 1
        withAnimation(.easeOut(duration: 0.2)) { toast = Toast(id: toastCount, notice: notice) }
        pendingNoticeText = QuizAnnouncer.speedNoticeText(notice)
    }

    private func continueOnce() {
        var next = input
        guard next.claimContinue() else { return }
        stored = next
        onContinue()
    }

    /// "Nochmal tippen" (R5.11): the same question with an empty field.
    private func retype() {
        onRetype()
        stored = QuizInput(question: question)
        QuizAnnouncer.question(question, hidesWord: hidesWord, prefix: nil)
    }

    private func readKeyboardHint() {
        guard hintQuestionID != question.id, model.showsKeyboardHint(for: question) else { return }
        hintQuestionID = question.id
        model.markKeyboardHintShown()
    }
}

#if DEBUG
#Preview("Meaning, multiple choice") {
    QuestionView(question: Question.previewMeaning, outcome: nil, canRetype: false, submit: { _ in nil }, onContinue: {}, onRetype: {})
        .environment(AppModel.firstLaunch)
}

#Preview("Meaning, multiple choice, correct") {
    QuestionView(question: Question.previewMeaning, outcome: .correct, canRetype: false, submit: { _ in nil }, onContinue: {}, onRetype: {})
        .environment(AppModel.firstLaunch)
}

#Preview("Stage change: up in a lesson") {
    QuestionView(question: Question.previewMeaning, outcome: .correct, canRetype: false, submit: { _ in nil }, onContinue: {}, onRetype: {},
                 stageChange: StageChange(from: 0, to: 1))
        .environment(AppModel.firstLaunch)
}

#Preview("Stage change: up in a review") {
    QuestionView(question: Question.previewRecall, outcome: .correct, canRetype: false, submit: { _ in nil }, onContinue: {}, onRetype: {},
                 stageChange: StageChange(from: 1, to: 2))
        .environment(AppModel.firstLaunch)
}

#Preview("Stage change: down after a mistake") {
    QuestionView(question: Question.previewTypingGerman, outcome: .correct, canRetype: false, submit: { _ in nil }, onContinue: {}, onRetype: {},
                 stageChange: StageChange(from: 6, to: 5))
        .environment(AppModel.firstLaunch)
}

#Preview("Stage change: partial facet (Richtig!)") {
    QuestionView(question: Question.previewMeaning, outcome: .correct, canRetype: false, submit: { _ in nil }, onContinue: {}, onRetype: {},
                 stageChange: nil)
        .environment(AppModel.firstLaunch)
}

#Preview("Stage change: reaching Geerntet") {
    QuestionView(question: Question.previewRecall, outcome: .correct, canRetype: false, submit: { _ in nil }, onContinue: {}, onRetype: {},
                 stageChange: StageChange(from: 8, to: 9))
        .environment(AppModel.firstLaunch)
}

#Preview("Stage change: typo, up") {
    QuestionView(question: Question.previewTypingGerman, outcome: .correctWithTypo(matched: "Wasser"), canRetype: false, submit: { _ in nil }, onContinue: {}, onRetype: {},
                 stageChange: StageChange(from: 4, to: 5))
        .environment(AppModel.firstLaunch)
}

#Preview("Meaning, multiple choice, wrong") {
    QuestionView(question: Question.previewMeaning, outcome: .wrong(diff: nil), canRetype: true, submit: { _ in nil }, onContinue: {}, onRetype: {})
        .environment(AppModel.firstLaunch)
}

#Preview("Meaning, typing German") {
    QuestionView(question: Question.previewTypingGerman, outcome: nil, canRetype: true, submit: { _ in nil }, onContinue: {}, onRetype: {})
        .environment(AppModel.firstLaunch)
}

#Preview("Meaning, typo accepted") {
    QuestionView(question: Question.previewTypingGerman, outcome: .correctWithTypo(matched: "Wasser"), canRetype: false, submit: { _ in nil }, onContinue: {}, onRetype: {})
        .environment(AppModel.firstLaunch)
}

#Preview("Meaning, typing, wrong") {
    QuestionView(question: Question.previewTypingGerman, outcome: .wrong(diff: nil), canRetype: true, submit: { _ in nil }, onContinue: {}, onRetype: {})
        .environment(AppModel.firstLaunch)
}

#Preview("Retry: wrong script (type and submit)") {
    QuestionView(question: Question.previewTypingGerman, outcome: nil, canRetype: false,
                 submit: { _ in .wrongScript }, onContinue: {}, onRetype: {})
        .environment(AppModel.firstLaunch)
}

#Preview("Recall, typing Korean") {
    QuestionView(question: Question.previewTypingKorean, outcome: nil, canRetype: true, submit: { _ in nil }, onContinue: {}, onRetype: {})
        .environment(AppModel.firstLaunch)
}

#Preview("Recall, typing Korean, wrong with diff") {
    QuestionView(question: Question.previewTypingKorean, outcome: .wrong(diff: [0]), canRetype: true, submit: { _ in nil }, onContinue: {}, onRetype: {})
        .environment(AppModel.firstLaunch)
}

#Preview("Retry: other item (type and submit)") {
    QuestionView(question: Question.previewTypingKorean, outcome: nil, canRetype: false,
                 submit: { _ in .otherItem(hint: "ich") }, onContinue: {}, onRetype: {})
        .environment(AppModel.firstLaunch)
}

#Preview("Recall, tiles") {
    QuestionView(question: Question.previewRecall, outcome: nil, canRetype: false, submit: { _ in nil }, onContinue: {}, onRetype: {})
        .environment(AppModel.firstLaunch)
}

#Preview("Recall, tiles, correct") {
    QuestionView(question: Question.previewRecall, outcome: .correct, canRetype: false, submit: { _ in nil }, onContinue: {}, onRetype: {})
        .environment(AppModel.firstLaunch)
}

#Preview("Recall, tiles, wrong with diff") {
    QuestionView(question: Question.previewRecall, outcome: .wrong(diff: [0]), canRetype: false, submit: { _ in nil }, onContinue: {}, onRetype: {})
        .environment(AppModel.firstLaunch)
}

#Preview("Recall, tiles, one-time keyboard hint") {
    // Stage 5 would type Recall, but no Korean keyboard is active (R10.1, R10.2).
    let question = Question.previewRecall
    let model = AppModel.preview(keyboard: FixedKeyboardDetector(isKoreanKeyboardActive: false)) { store, _, now in
        store.overwrite([ItemState(itemID: question.itemID, stage: 5, unlockedAt: now, startedAt: now, nextReviewAt: now)], at: now)
    }
    return QuestionView(question: question, outcome: nil, canRetype: false, submit: { _ in nil }, onContinue: {}, onRetype: {})
        .environment(model)
}

#Preview("Recall, one syllable") {
    QuestionView(question: Question.previewRecallSingle, outcome: nil, canRetype: false, submit: { _ in nil }, onContinue: {}, onRetype: {})
        .environment(AppModel.firstLaunch)
}
#endif
