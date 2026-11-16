import SwiftUI
import KoreanCore

/// Recall by tiles (design §5, R10.1): tap a tile to place it, tap a placed tile to take it
/// back, "Prüfen" to submit. A one-syllable word works the same way with 4 tiles to pick from;
/// a different interaction would give away the syllable count.
struct SyllableTilesView: View {
    let board: TileBoard
    let isAnswered: Bool
    /// Bumped by the parent on a retry: shakes the answer row.
    let shake: Int
    /// Places or removes the tile with this id.
    let onToggle: (Int) -> Void
    /// "Prüfen".
    let onSubmit: () -> Void

    /// Tile width grows with Dynamic Type so a syllable never gets clipped.
    @ScaledMetric(relativeTo: .title2) private var tileWidth = 64
    /// Counts taps only: a reset for the next question must not trigger the selection haptic.
    @State private var taps = 0

    private var columns: [GridItem] { [GridItem(.adaptive(minimum: tileWidth), spacing: 10)] }

    var body: some View {
        VStack(spacing: 16) {
            placedRow
            pool
            if !isAnswered {
                Button(action: onSubmit) { Text("common.check") }
                    .primaryButtonStyle()
                    .disabled(!board.canSubmit)
            }
        }
        .sensoryFeedback(.selection, trigger: taps)
    }

    private var placedRow: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(board.placed) { tile in
                tileButton(tile, hint: Text("quiz.tiles.removehint", tableName: "Quiz"))
            }
        }
        .frame(maxWidth: .infinity, minHeight: tileWidth, alignment: .leading)
        .padding(10)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .retryShake(trigger: shake)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("quiz.tiles.answer", tableName: "Quiz"))
    }

    private var pool: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(board.tiles) { tile in
                // A placed tile leaves an invisible slot so the pool does not reflow.
                tileButton(tile, hint: Text("quiz.tiles.addhint", tableName: "Quiz"))
                    .opacity(board.isPlaced(tile.id) ? 0 : 1)
                    .accessibilityHidden(board.isPlaced(tile.id))
                    .disabled(board.isPlaced(tile.id))
            }
        }
    }

    private func tileButton(_ tile: Tile, hint: Text) -> some View {
        Button {
            taps += 1
            onToggle(tile.id)
        } label: {
            KoreanText(String(tile.syllable), size: .headline)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .secondaryButtonStyle()
        .disabled(isAnswered)
        .accessibilityHint(hint)
    }
}
