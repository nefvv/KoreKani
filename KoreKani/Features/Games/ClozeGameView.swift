import KoreanCore
import SwiftUI

/// "Lückentext": a little story with several gaps (R31.9, `StoryGameView`). Learners whose words fill no
/// story yet get single sentences with a gap, its translation and four words to choose from (R31.8).
struct ClozeGameView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.feedbackPlayer) private var feedback
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var game = ClozeGameModel()

    var body: some View {
        SessionContainer(
            progress: game.progress, onEnd: { dismiss() }, mood: game.mood, showsSpeedMode: false
        ) {
            content
        }
        .task { if !game.isDealt { game.deal(model) } }
        // VoiceOver stays on the tapped word: say what came of it, and later the next sentence.
        .onChange(of: game.round?.chosen) { _, chosen in
            guard let question = game.round?.current else { return }
            let sentence = question.sentence
            if let chosen {
                GameAnnouncer.answer(isRight: chosen == sentence.gap, .korean(sentence.sentence))
            } else {
                GameAnnouncer.post(spokenGap(sentence) + AttributedString(" " + sentence.translation))
            }
        }
    }

    @ViewBuilder private var content: some View {
        if let story = game.story {
            if game.showsStorySummary {
                GameSummaryView(
                    kind: .cloze, blossoms: story.blossoms,
                    detail: Text("games.story.detail \(story.correctCount) \(story.gaps.count)", tableName: "Games"),
                    words: story.gaps.map(\.item), onAgain: { game.deal(model) }, onDone: { dismiss() }
                )
            } else {
                StoryGameView(
                    round: story, onSelect: game.select, onPlace: game.place,
                    onCheck: { game.check(model: model, feedback: feedback) },
                    onNext: { game.finishStory(feedback: feedback) }
                )
            }
        } else if let round = game.round {
            if let question = round.current {
                view(of: question, chosen: round.chosen)
            } else {
                GameSummaryView(
                    kind: .cloze, blossoms: round.blossoms,
                    detail: Text("games.cloze.detail \(round.correctCount) \(round.questions.count)", tableName: "Games"),
                    words: round.questions.map(\.item), onAgain: { game.deal(model) }, onDone: { dismiss() }
                )
            }
        } else if game.isDealt {
            GameUnavailableView(message: Text("games.cloze.few", tableName: "Games")) { dismiss() }
        }
    }

    private func view(of question: ClozeRound.Question, chosen: String?) -> some View {
        let sentence = question.sentence
        return ScrollView {
            VStack(spacing: 20) {
                Card {
                    VStack(spacing: 8) {
                        if chosen == nil {
                            gapText(sentence)
                        } else {
                            let full = sentence.sentence
                            let start = full.index(full.startIndex, offsetBy: sentence.before.count)
                            KoreanText(
                                full, size: .headline,
                                emphasized: start..<full.index(start, offsetBy: sentence.gap.count)
                            )
                        }
                        Text(sentence.translation).foregroundStyle(theme.secondaryText)
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                }
                if chosen != nil {
                    HStack(spacing: 8) {
                        VStack(spacing: 2) {
                            KoreanText(question.item.korean, size: .headline)
                            Text(question.item.meaning(for: model.content.locale).primary)
                        }
                        .accessibilityElement(children: .combine)
                        SpeakButton(text: sentence.sentence)
                    }
                }
                options(of: question, chosen: chosen)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding()
        }
        .safeAreaInset(edge: .bottom) {
            if chosen != nil {
                Button { game.advance(model: model, feedback: feedback) } label: { Text("common.next") }
                    .primaryButtonStyle()
                    .padding()
            }
        }
    }

    /// The gap has one fixed width, so it says nothing about the length of the word.
    private func gapText(_ sentence: ClozeSentence) -> some View {
        KoreanText(sentence.before + "＿＿＿" + sentence.after, size: .headline)
            .accessibilityLabel(Text(spokenGap(sentence)))
            .accessibilityIdentifier("question-prompt")
    }

    private func spokenGap(_ sentence: ClozeSentence) -> AttributedString {
        .korean(sentence.before)
            + AttributedString(" " + String(localized: "games.cloze.gap", table: "Games") + " ")
            + .korean(sentence.after)
    }

    private func options(of question: ClozeRound.Question, chosen: String?) -> some View {
        let columns = typeSize.isAccessibilitySize ? 1 : 2
        return Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            ForEach(Array(stride(from: 0, to: question.options.count, by: columns)), id: \.self) { start in
                GridRow {
                    ForEach(question.options[start..<min(start + columns, question.options.count)], id: \.self) { option in
                        let isRight = option == question.sentence.gap
                        Button { game.choose(option, feedback: feedback) } label: {
                            KoreanText(option, size: .headline)
                        }
                        .buttonStyle(GameOptionButtonStyle(
                            state: chosen == nil ? .idle : isRight ? .right : option == chosen ? .wrong : .idle
                        ))
                        .disabled(chosen != nil)
                        .accessibilityIdentifier(gamesOptionIdentifier(isRight: isRight))
                    }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// The running game; a finished round is recorded exactly once, by the step that finishes it.
@Observable @MainActor
final class ClozeGameModel {
    private(set) var story: StoryRound?
    private(set) var showsStorySummary = false
    /// Single sentences, only when no story fits.
    private(set) var round: ClozeRound?
    private(set) var isDealt = false
    private(set) var mood: MascotMood = .idle
    @ObservationIgnored private lazy var stories = (try? Story.loadAll()) ?? []
    @ObservationIgnored private lazy var categories = (try? WordCategories.load()) ?? WordCategories(categoryOfItem: [:])

    /// Tests pass their own stories.
    init(stories: [Story]? = nil) {
        if let stories { self.stories = stories }
    }

    var progress: Double { story?.progress ?? round?.progress ?? 0 }

    func deal(_ model: AppModel) {
        let deal = model.makeGameDeal()
        story = StoryRound.make(
            deal: deal, stories: stories, categories: categories, played: model.settings.playedStories
        )
        showsStorySummary = false
        round = story == nil ? sentences(deal, model) : nil
        mood = .idle
        isDealt = true
    }

    private func sentences(_ deal: GameDeal, _ model: AppModel) -> ClozeRound? {
        let unlocked = model.content.levels
            .filter { model.unlockedLevels.contains($0.level) }
            .flatMap(\.items)
        return ClozeRound.make(deal: deal, unlocked: unlocked)
    }

    func select(_ gap: Int) { story?.select(gap) }

    func place(_ word: String) { story?.place(word) }

    /// The story counts with its check, even when the learner closes it before the summary.
    func check(model: AppModel, feedback: any FeedbackPlaying) {
        guard story?.check() == true, let story else { return }
        mood = story.blossoms > 1 ? .happy : .oops
        feedback.play(story.blossoms > 1 ? .correct : .wrong)
        model.settings.playedStories = model.settings.playedStories.filter { $0 != story.storyID } + [story.storyID]
        model.recordGameFinished(blossoms: story.blossoms)
    }

    func finishStory(feedback: any FeedbackPlaying) {
        guard story?.isChecked == true, !showsStorySummary else { return }
        showsStorySummary = true
        feedback.play(.finish)
    }

    func choose(_ option: String, feedback: any FeedbackPlaying) {
        guard let isRight = round?.choose(option) else { return }
        mood = isRight ? .happy : .oops
        feedback.play(isRight ? .correct : .wrong)
    }

    func advance(model: AppModel, feedback: any FeedbackPlaying) {
        guard round?.chosen != nil else { return }
        round?.advance()
        mood = .idle
        if let round, round.isFinished {
            feedback.play(.finish)
            model.recordGameFinished(blossoms: round.blossoms)
        }
    }
}

#if DEBUG
#Preview {
    ClozeGameView().appEnvironment(AppModel.gamesPreview)
}
#endif
