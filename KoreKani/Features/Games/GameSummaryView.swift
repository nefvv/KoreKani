import KoreanCore
import SwiftUI

/// The end of every game (R31.5): Kani, 1–3 "Blüten", a line about the result, the words of the game with
/// their meaning, "Nochmal" and "Fertig". The game shows it inside its own `NavigationStack`, plays
/// `.finish` and calls `model.recordGameFinished(blossoms:)` once.
struct GameSummaryView: View {
    let kind: GameKind
    /// 1…3
    let blossoms: Int
    /// "In 3 Versuchen gelöst", from the game's own catalog.
    let detail: Text
    let words: [ContentItem]
    let onAgain: () -> Void
    let onDone: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @ScaledMetric(relativeTo: .largeTitle) private var blossomSize = 40
    /// "Fertig" appears where "Weiter" was: a double tap there must not close the summary unseen.
    @State private var takesTaps = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                MascotView(mood: blossoms >= 3 ? .celebrating : .happy)
                Text(kind.gamesName).font(.title2.bold())
                if blossoms > 0 {
                    VStack(spacing: 4) {
                        HStack(spacing: 8) {
                            ForEach(0..<blossoms, id: \.self) { _ in BlossomIcon(size: blossomSize) }
                        }
                        Text("games.summary.blossoms \(blossoms)", tableName: "Games").font(.headline)
                    }
                }
                detail.foregroundStyle(theme.secondaryText)
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(words) { word in
                            VStack(alignment: .leading, spacing: 2) {
                                KoreanText(word.korean, size: .headline)
                                Text(word.meaning(for: model.content.locale).primary)
                                    .foregroundStyle(theme.secondaryText)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding()
        }
        .task {
            try? await Task.sleep(for: .milliseconds(400))
            takesTaps = true
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                Button(action: onAgain) { Text("games.again", tableName: "Games") }
                    .secondaryButtonStyle()
                    .accessibilityIdentifier("game-again")
                Button(action: onDone) { Text("common.done") }
                    .primaryButtonStyle()
                    .accessibilityIdentifier("game-done")
            }
            .allowsHitTesting(takesTaps)
            .padding()
            .background(theme.background)
        }
    }
}

#if DEBUG
#Preview {
    let model = AppModel.gamesPreview
    return GameSummaryView(
        kind: .sort, blossoms: 2, detail: Text("games.sort.detail \(7) \(10)", tableName: "Games"),
        words: Array(model.content.allItems.prefix(10)), onAgain: {}, onDone: {}
    )
    .themedScreen()
    .appEnvironment(model)
}
#endif
