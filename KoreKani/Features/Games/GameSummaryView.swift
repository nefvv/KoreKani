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

    var body: some View { detail }
}
