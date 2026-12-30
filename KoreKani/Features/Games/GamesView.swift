import KoreanCore
import SwiftUI

/// The tab "Spiele" (R31): the cherry tree and the four games, locked until the day's reviews are done.
struct GamesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.startSession) private var startSession
    @Environment(\.theme) private var theme

    var body: some View {
        let gate = model.gameGate
        ScrollView {
            VStack(spacing: 16) {
                treeCard
                switch gate {
                case .open:
                    EmptyView()
                case .locked(let remaining):
                    lockedNotice(Text("games.locked \(remaining)", tableName: "Games")) {
                        Button { startSession(.reviews) } label: {
                            Text("games.locked.reviews", tableName: "Games")
                        }
                        .primaryButtonStyle()
                    }
                case .tooFewWords(let missing):
                    lockedNotice(Text("games.few \(missing)", tableName: "Games")) {
                        if model.lessonReadyCount > 0 {
                            Button { startSession(.lessons) } label: {
                                Text("games.few.lessons", tableName: "Games")
                            }
                            .primaryButtonStyle()
                        }
                    }
                }
                ForEach(GameKind.allCases) { kind in
                    gameCard(kind, isOpen: gate == .open)
                }
            }
            .padding()
        }
        .themedScreen()
        .navigationTitle(Text("games.title", tableName: "Games"))
    }

    private var treeCard: some View {
        Card {
            VStack(spacing: 8) {
                BlossomTreeView(blossoms: model.settings.blossoms)
                Text("games.blossoms \(model.settings.blossoms)", tableName: "Games")
                    .font(.headline)
                    .accessibilityIdentifier("games-blossoms")
                Text("games.blossoms.hint", tableName: "Games")
                    .font(.footnote)
                    .foregroundStyle(theme.secondaryText)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
        }
    }

    private func lockedNotice(_ message: Text, @ViewBuilder action: () -> some View) -> some View {
        VStack(spacing: 12) {
            MascotView(mood: .thinking)
            message.font(.headline).multilineTextAlignment(.center)
            action()
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("games-locked")
    }

    private func gameCard(_ kind: GameKind, isOpen: Bool) -> some View {
        Button { startSession(.game(kind)) } label: {
            Card {
                HStack(spacing: 12) {
                    Image(systemName: kind.gamesSymbol)
                        .font(.title2)
                        .foregroundStyle(theme.tint)
                        .frame(minWidth: 40)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(kind.gamesName).font(.headline)
                        Text(kind.gamesAbout).font(.subheadline).foregroundStyle(theme.secondaryText)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: isOpen ? "chevron.right" : "lock.fill")
                        .foregroundStyle(theme.secondaryText)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(theme.text)
            }
        }
        .buttonStyle(.plain)
        .disabled(!isOpen)
        .opacity(isOpen ? 1 : 0.55)
        .accessibilityValue(isOpen ? Text(verbatim: "") : Text("games.locked.value", tableName: "Games"))
        .accessibilityIdentifier("game-\(kind.rawValue)")
    }
}

#if DEBUG
#Preview("Spiele offen") {
    NavigationStack { GamesView() }.appEnvironment(AppModel.gamesPreview)
}

#Preview("Zu wenige Wörter") {
    NavigationStack { GamesView() }.appEnvironment(AppModel.firstLaunch)
}

#Preview("Gesperrt") {
    NavigationStack { GamesView() }.appEnvironment(AppModel.reviewsAndLessons)
}
#endif
