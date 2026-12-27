import SwiftUI

/// The prompt of a listening question (R25.1): a big speaker button instead of the written word, and
/// "Wort zeigen" for a place where listening is not possible. Showing the word costs nothing.
///
/// Hidden parts keep their space, so the answers below do not move when the word appears (a tap
/// could land on the wrong one).
struct ListeningPrompt: View {
    let korean: String
    /// After the answer or "Wort zeigen".
    let showsWord: Bool
    let onShowWord: () -> Void

    @Environment(\.pronouncer) private var pronouncer
    @Environment(\.theme) private var theme
    @ScaledMetric(relativeTo: .largeTitle) private var symbolSize = 44

    var body: some View {
        VStack(spacing: 8) {
            Button { pronouncer.speak(korean) } label: {
                Label {
                    Text("quiz.listening.play", tableName: "Quiz")
                } icon: {
                    Image(systemName: "speaker.wave.3.fill")
                }
                .labelStyle(.iconOnly)
                .font(.system(size: min(symbolSize, 80)))
                .padding(20)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(theme.tint)
            .accessibilityIdentifier("listening-play")
            ZStack {
                Text("quiz.listening.title", tableName: "Quiz")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(theme.text)
                    .multilineTextAlignment(.center)
                    .opacity(showsWord ? 0 : 1)
                    .accessibilityHidden(showsWord)
                KoreanText(korean, size: .title)
                    .opacity(showsWord ? 1 : 0)
                    .accessibilityHidden(!showsWord)
                    .accessibilityIdentifier("question-prompt")
            }
            Button(action: onShowWord) {
                Text("quiz.listening.show", tableName: "Quiz")
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .foregroundStyle(theme.tint)
            .opacity(showsWord ? 0 : 1)
            .disabled(showsWord)
            .accessibilityHidden(showsWord)
            .accessibilityIdentifier("listening-show")
        }
    }
}

#if DEBUG
#Preview("Hörfrage") {
    VStack {
        ListeningPrompt(korean: "물", showsWord: false) {}
        ListeningPrompt(korean: "물", showsWord: true) {}
    }
        .padding()
        .environment(\.pronouncer, RecordingPronouncer())
}
#endif
