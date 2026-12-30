import KoreanCore
import SwiftUI

/// "Sortieren" (R31.7): one word at a time into one of 2–3 topics.
struct SortGameView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.feedbackPlayer) private var feedback
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @State private var game = SortGameModel()

    var body: some View {
        SessionContainer(
            progress: game.round?.progress ?? 0, onEnd: { dismiss() }, mood: game.mood, showsSpeedMode: false
        ) {
            content
        }
        .task { if !game.isDealt { game.deal(model) } }
    }

    @ViewBuilder private var content: some View {
        if let round = game.round {
            if let entry = round.current {
                question(entry, in: round)
            } else {
                GameSummaryView(
                    kind: .sort, blossoms: round.blossoms,
                    detail: Text("games.sort.detail \(round.correctCount) \(round.entries.count)", tableName: "Games"),
                    words: round.entries.map(\.item), onAgain: { game.deal(model) }, onDone: { dismiss() }
                )
            }
        } else if game.isDealt {
            GameUnavailableView(message: Text("games.sort.few", tableName: "Games")) { dismiss() }
        }
    }

    private func question(_ entry: SortRound.Entry, in round: SortRound) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                Text("games.sort.prompt", tableName: "Games").font(.headline)
                KoreanText(entry.item.korean, size: .hero)
                    .accessibilityIdentifier("question-prompt")
                if round.chosen != nil {
                    VStack(spacing: 4) {
                        Text(entry.item.meaning(for: model.content.locale).primary).font(.title3)
                        Text("games.sort.right \(Text(entry.category.gamesName))", tableName: "Games")
                            .font(.headline)
                    }
                    .accessibilityElement(children: .combine)
                }
                VStack(spacing: 12) {
                    ForEach(round.categories) { category in
                        Button { game.choose(category, model: model, feedback: feedback) } label: {
                            Label {
                                Text(category.gamesName).font(.title3.weight(.semibold))
                            } icon: {
                                Image(systemName: category.gamesSymbol).foregroundStyle(theme.tint)
                            }
                        }
                        .buttonStyle(GameOptionButtonStyle(state: state(of: category, entry: entry, round: round)))
                        .disabled(round.chosen != nil)
                        .accessibilityIdentifier(gamesOptionIdentifier(isRight: category == entry.category))
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding()
        }
        .safeAreaInset(edge: .bottom) {
            if round.chosen != nil {
                Button { game.advance(model: model, feedback: feedback) } label: { Text("common.next") }
                    .primaryButtonStyle()
                    .padding()
            }
        }
    }

    private func state(of category: WordCategory, entry: SortRound.Entry, round: SortRound) -> GameOptionButtonStyle.State {
        guard let chosen = round.chosen else { return .idle }
        if category == entry.category { return .right }
        return category == chosen ? .wrong : .idle
    }
}

/// The running game; a finished round is recorded exactly once, by the step that finishes it.
@Observable @MainActor
final class SortGameModel {
    private(set) var round: SortRound?
    private(set) var isDealt = false
    private(set) var mood: MascotMood = .idle
    private var categories: WordCategories?

    init(categories: WordCategories? = nil) {
        self.categories = categories
    }

    func deal(_ model: AppModel) {
        let topics = categories ?? (try? WordCategories.load()) ?? WordCategories(categoryOfItem: [:])
        categories = topics
        round = SortRound.make(deal: model.makeGameDeal(), categories: topics)
        mood = .idle
        isDealt = true
    }

    /// A right answer goes straight on; a wrong one stays until "Weiter".
    func choose(_ category: WordCategory, model: AppModel, feedback: any FeedbackPlaying) {
        guard let isRight = round?.choose(category) else { return }
        mood = isRight ? .happy : .oops
        feedback.play(isRight ? .correct : .wrong)
        if isRight { advance(model: model, feedback: feedback) }
    }

    func advance(model: AppModel, feedback: any FeedbackPlaying) {
        guard round?.chosen != nil else { return }
        round?.advance()
        if let round, round.isFinished {
            feedback.play(.finish)
            model.recordGameFinished(blossoms: round.blossoms)
        }
    }
}

private extension WordCategory {
    var gamesName: LocalizedStringResource {
        switch self {
        case .animals: LocalizedStringResource("games.category.animals", table: "Games")
        case .food: LocalizedStringResource("games.category.food", table: "Games")
        case .household: LocalizedStringResource("games.category.household", table: "Games")
        case .clothing: LocalizedStringResource("games.category.clothing", table: "Games")
        case .body: LocalizedStringResource("games.category.body", table: "Games")
        case .places: LocalizedStringResource("games.category.places", table: "Games")
        case .nature: LocalizedStringResource("games.category.nature", table: "Games")
        case .time: LocalizedStringResource("games.category.time", table: "Games")
        case .family: LocalizedStringResource("games.category.family", table: "Games")
        case .jobs: LocalizedStringResource("games.category.jobs", table: "Games")
        case .school: LocalizedStringResource("games.category.school", table: "Games")
        case .transport: LocalizedStringResource("games.category.transport", table: "Games")
        case .feelings: LocalizedStringResource("games.category.feelings", table: "Games")
        case .leisure: LocalizedStringResource("games.category.leisure", table: "Games")
        }
    }

    var gamesSymbol: String {
        switch self {
        case .animals: "pawprint.fill"
        case .food: "fork.knife"
        case .household: "house.fill"
        case .clothing: "tshirt.fill"
        case .body: "figure.stand"
        case .places: "mappin.and.ellipse"
        case .nature: "leaf.fill"
        case .time: "clock.fill"
        case .family: "figure.2.and.child.holdinghands"
        case .jobs: "briefcase.fill"
        case .school: "graduationcap.fill"
        case .transport: "bus.fill"
        case .feelings: "heart.fill"
        case .leisure: "sportscourt.fill"
        }
    }
}

#if DEBUG
#Preview {
    SortGameView().appEnvironment(AppModel.gamesPreview)
}
#endif
