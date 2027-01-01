import SwiftUI
import KoreanCore

/// A lesson session (T6.3), presented by `RootView` as a `fullScreenCover`: the lesson cards
/// (R4.3, R4.4), then the lesson quiz (R4.5–R4.8). Closes itself right after the last item is
/// passed (after "Weiter" the correct banner stays on screen while the cover slides away; Home then
/// shows the next step, P1) and when the learner leaves with the "X".
/// There is no way back from the quiz to the cards: the quiz is the check of what was shown.
struct LessonFlowView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.feedbackPlayer) private var feedbackPlayer
    /// Created once on appear, so the batch is taken once (R4.2), not on every view update.
    @State private var flow: LessonFlowModel?
    @State private var isClosing = false

    var body: some View {
        SessionContainer(progress: flow?.progress ?? 0, onEnd: end, mood: MascotMood(outcome: flow?.shownOutcome)) {
            if let flow {
                content(flow)
            }
        }
        .onAppear {
            if flow == nil { flow = LessonFlowModel(model: model) }
        }
        .onChange(of: flow?.phase) { _, phase in
            guard phase == .finished else { return }
            if flow?.isCompleted == true { playFinish() }
            close()
        }
    }

    @ViewBuilder
    private func content(_ flow: LessonFlowModel) -> some View {
        switch flow.phase {
        case .cards:
            LessonCardPager(flow: flow)
        case .quiz, .finished:
            // One case for both phases: the same QuestionView stays while the flow closes.
            if let question = flow.shownQuestion {
                // One QuestionView for the whole quiz, never `.id(question.id)` (design §8).
                QuestionView(
                    question: question,
                    outcome: flow.shownOutcome,
                    canRetype: flow.canRetype,
                    submit: { flow.submit($0) },
                    onContinue: { flow.advance() },
                    onRetype: { flow.retype() },
                    onAddSynonym: { flow.addSynonym($0) },
                    stageChange: flow.stageChange,
                    speedNoticeShowsStage: false
                )
                .allowsHitTesting(flow.phase == .quiz)
            }
        case .empty:
            LessonEmptyView(onClose: close)
        }
    }

    /// The player outlives the closing cover; the wait lets a speed-mode chime end.
    private func playFinish() {
        let delay = QuizCues.delay(followsCue: true, sounds: model.settings.sounds)
        Task { [feedbackPlayer] in
            if let delay { try? await Task.sleep(for: delay) }
            feedbackPlayer.play(.finish)
        }
    }

    private func end() {
        flow?.end()
        close()
    }

    /// Dismisses once, whether the quiz finished or the "X" was tapped.
    private func close() {
        guard !isClosing else { return }
        isClosing = true
        dismiss()
    }
}

/// Shown instead of closing at once when nothing is lesson-ready: dismissing a cover while it is
/// still being presented can be dropped.
private struct LessonEmptyView: View {
    let onClose: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label {
                Text("lessons.empty", tableName: "Lessons")
            } icon: {
                Image(systemName: "checkmark.circle")
            }
        } actions: {
            Button(action: onClose) {
                Text("common.close")
            }
            .primaryButtonStyle()
            .padding(.horizontal)
        }
    }
}

/// The lesson cards with "2 / 5", "Zurück", "Weiter" / "Quiz starten" and swipe (R4.4), and the two ways to
/// say that a word is not new (R4.9).
///
/// The swipe is a simultaneous gesture judged only when it ends and only when clearly horizontal,
/// so vertical scrolling of a long card is untouched. It pages between cards but never starts the
/// quiz: that stays the explicit "Quiz starten" (no way back). VoiceOver users page with the
/// buttons, which are always present.
private struct LessonCardPager: View {
    let flow: LessonFlowModel
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pronouncer) private var pronouncer
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 16) {
            Text("lessons.progress \(flow.cardIndex + 1) \(flow.items.count)", tableName: "Lessons")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(theme.secondaryText)
                .accessibilityLabel(Text("lessons.progress.accessibility \(flow.cardIndex + 1) \(flow.items.count)", tableName: "Lessons"))
            if let marked = flow.marked, !typeSize.isAccessibilitySize { markedNote(marked) }
            if let item = flow.currentCard {
                ScrollView {
                    VStack(spacing: 16) {
                        // Large text needs the whole height for the card: the rest scrolls with it.
                        if let marked = flow.marked, typeSize.isAccessibilitySize { markedNote(marked) }
                        WordCard(item: item, locale: model.content.locale)
                            .padding(.horizontal)
                        if typeSize.isAccessibilitySize {
                            VStack(spacing: 8) {
                                markButton(.some)
                                markButton(.good)
                            }
                            .padding(.horizontal)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
                .id(item.id) // collapses the examples again on a new card
                .transition(.opacity)
            }
            buttons
        }
        .padding(.vertical)
        // Auto-play (R16.3): the Korean word of each card that appears.
        .task(id: flow.currentCard?.id) {
            guard let item = flow.currentCard else { return }
            PronunciationAutoPlay.speak(item, enabled: model.settings.autoPlayAudio, with: pronouncer)
        }
        // Leaving with the "X" stops the card's word at once. Starting the quiz stops it in the
        // button instead: this callback can come after the quiz's first question has appeared
        // (after the removal transition) and would cut off its spoken prompt (R16.3).
        .onDisappear { if flow.phase != .quiz { pronouncer.stop() } }
        .simultaneousGesture(
            DragGesture(minimumDistance: 40).onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height) * 1.5 else { return }
                if value.translation.width < 0 {
                    guard !flow.isLastCard else { return }
                    animate { flow.nextCard() }
                } else {
                    animate { flow.previousCard() }
                }
            }
        )
    }

    /// What happened to the word just marked, with the way back.
    private func markedNote(_ marked: LessonFlowModel.Marked) -> some View {
        let group = marked.familiarity.group
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            Image(systemName: group.symbolName).foregroundStyle(theme.stageColor(group)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                KoreanText(marked.item.korean, size: .body, weight: .semibold)
                Text(marked.familiarity.savedText).font(.footnote)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button { animate { flow.undoMark() } } label: {
                Text("lessons.known.undo", tableName: "Lessons")
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .foregroundStyle(theme.tint)
            .accessibilityIdentifier("lesson-undo")
        }
        .foregroundStyle(theme.text)
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.border) }
        .padding(.horizontal)
    }

    private func markButton(_ familiarity: LessonFlowModel.Familiarity) -> some View {
        Button {
            animate { flow.mark(familiarity) }
            AccessibilityNotification.Announcement(String(localized: familiarity.savedText)).post()
        } label: {
            VStack(spacing: 2) {
                Text(familiarity.title).font(.subheadline.weight(.semibold))
                Label {
                    Text(familiarity.group.displayName).foregroundStyle(theme.secondaryText)
                } icon: {
                    Image(systemName: familiarity.group.symbolName).foregroundStyle(theme.stageColor(familiarity.group))
                }
                .font(.caption)
            }
        }
        .secondaryButtonStyle()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(familiarity == .some ? "lesson-known-some" : "lesson-known-good")
    }

    private var buttons: some View {
        VStack(spacing: 8) {
            if typeSize.isAccessibilitySize {
                nextButton
                backButton
            } else {
                // Side by side, so that two more buttons leave the card its room.
                HStack(spacing: 8) {
                    markButton(.some)
                    markButton(.good)
                }
                HStack(spacing: 8) {
                    backButton
                    nextButton
                }
            }
        }
        .padding(.horizontal)
    }

    private var nextButton: some View {
        Button {
            // The last card's word must not run on into the quiz; a Meaning prompt that the
            // quiz speaks comes after this stop.
            if flow.isLastCard { pronouncer.stop() }
            animate { flow.nextCard() }
        } label: {
            if flow.isLastCard {
                Text("lessons.startQuiz", tableName: "Lessons")
            } else {
                Text("common.next")
            }
        }
        .primaryButtonStyle()
    }

    private var backButton: some View {
        Button {
            animate { flow.previousCard() }
        } label: {
            Text("common.back")
        }
        .secondaryButtonStyle()
        .disabled(flow.isFirstCard)
    }

    /// A short cross-fade between cards; none with Reduce Motion.
    private func animate(_ change: () -> Void) {
        if reduceMotion {
            change()
        } else {
            withAnimation(.easeInOut(duration: 0.2), change)
        }
    }
}

private extension LessonFlowModel.Familiarity {
    var group: StageGroup { self == .some ? .plant : .harvested }

    var title: LocalizedStringResource {
        switch self {
        case .some: LocalizedStringResource("lessons.known.some", table: "Lessons")
        case .good: LocalizedStringResource("lessons.known.good", table: "Lessons")
        }
    }

    var savedText: LocalizedStringResource {
        switch self {
        case .some: LocalizedStringResource("lessons.known.saved.some", table: "Lessons")
        case .good: LocalizedStringResource("lessons.known.saved.good", table: "Lessons")
        }
    }
}

#if DEBUG
#Preview("Karten") {
    LessonFlowView().environment(AppModel.firstLaunch)
}

#Preview("Letzte Karte") {
    let model = AppModel.firstLaunch
    let flow = LessonFlowModel(model: model)
    for _ in flow.items.dropFirst() { flow.nextCard() }
    return SessionContainer(progress: flow.progress, onEnd: {}) {
        LessonCardPager(flow: flow)
    }
    .environment(model)
}

#Preview("Quiz") {
    let model = AppModel.firstLaunch
    let flow = LessonFlowModel(model: model)
    for _ in flow.items { flow.nextCard() }
    return SessionContainer(progress: flow.progress, onEnd: {}) {
        if let question = flow.question {
            QuestionView(question: question, outcome: flow.outcome, canRetype: false,
                         submit: { flow.submit($0) }, onContinue: { flow.advance() }, onRetype: {})
        }
    }
    .environment(model)
}

#Preview("Leer") {
    LessonFlowView().environment(AppModel.everythingLearned)
}
#endif
