import KoreanCore
import SwiftUI

/// Too few learned words suit the game (R31.3).
struct PuzzlesUnavailableView: View {
    let message: LocalizedStringResource
    let onClose: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                MascotView(mood: .thinking)
                Text(message)
                    .font(.title3)
                    .foregroundStyle(theme.text)
                    .multilineTextAlignment(.center)
                Button(action: onClose) { Text("common.close") }
                    .primaryButtonStyle()
            }
            .padding(32)
            .containerRelativeFrame(.vertical, alignment: .center) { height, _ in height }
        }
        .scrollBounceBehavior(.basedOnSize)
        .themedScreen()
    }
}

/// One Korean letter or syllable at a size the board has worked out.
struct PuzzlesGlyph: View {
    let text: String
    let size: CGFloat
    @Environment(\.koreanFont) private var koreanFont

    var body: some View {
        Text(AttributedString.korean(text))
            .hangulFont(koreanFont.font(size: size, weight: .semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }
}

#if DEBUG
#Preview("Zu wenige Wörter") {
    PuzzlesUnavailableView(message: LocalizedStringResource("puzzles.jamo.unavailable", table: "Puzzles"), onClose: {})
        .appEnvironment(AppModel.firstLaunch)
}
#endif
