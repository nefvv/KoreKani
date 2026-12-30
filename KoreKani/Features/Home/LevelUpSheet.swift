import SwiftUI
import KoreanCore

/// The sheet `RootView` presents on Home, once per level (design §3 "Sheets", T6.6).
///
/// `onStartLessons` is for "Neue Wörter lernen" only: call it, then `dismiss()`; `RootView`
/// starts the lessons after the sheet is gone. Any other button just dismisses.
struct LevelUpSheet: View {
    let kind: LevelUpKind
    let onStartLessons: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @Environment(\.showsMascot) private var showsMascot
    @Environment(\.feedbackPlayer) private var feedbackPlayer
    @State private var hasPlayed = false

    @ScaledMetric(relativeTo: .largeTitle) private var iconSize: CGFloat = 56

    var body: some View {
        // Scrolls at accessibility text sizes; centered when it fits. The button stays at the bottom.
        ScrollView {
            message
                .padding()
                .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            button.padding()
        }
        .background { HomeConfetti() }
        .themedScreen()
        .onAppear {
            guard !hasPlayed else { return }
            hasPlayed = true
            feedbackPlayer.play(.levelUp)
        }
    }

    private var message: some View {
        VStack(spacing: 16) {
            if showsMascot {
                MascotView(mood: .celebrating, size: 150)
            } else {
                Image(systemName: "party.popper.fill")
                    .font(.system(size: iconSize))
                    .foregroundStyle(theme.tint)
                    .accessibilityHidden(true)
            }
            switch kind {
            case .levelUp(let level, let newWordCount):
                Text("home.levelup.title \(level)", tableName: "Home")
                    .font(.largeTitle.bold()).multilineTextAlignment(.center)
                Text("home.levelup.words \(newWordCount)", tableName: "Home")
                    .font(.title3).foregroundStyle(theme.secondaryText).multilineTextAlignment(.center)
            case .allUnlocked(let level):
                Text("home.allunlocked.title", tableName: "Home")
                    .font(.largeTitle.bold()).multilineTextAlignment(.center)
                Text("home.allunlocked.body \(level)", tableName: "Home")
                    .font(.title3).foregroundStyle(theme.secondaryText).multilineTextAlignment(.center)
            }
        }
    }

    @ViewBuilder private var button: some View {
        switch kind {
        case .levelUp:
            Button {
                onStartLessons()
                dismiss()
            } label: {
                Text("home.lessons.title", tableName: "Home")
            }
            .primaryButtonStyle()
        case .allUnlocked:
            Button { dismiss() } label: { Text("common.done") }.primaryButtonStyle()
        }
    }
}

/// A few pieces falling once when the sheet appears. Positions are fixed by index (no randomness);
/// nothing is drawn with Reduce Motion.
private struct HomeConfetti: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fallen = false

    @Environment(\.theme) private var theme

    private var colors: [Color] {
        [theme.accent, theme.highlight, theme.success, theme.warning,
         theme.facetColor(.meaning), theme.stageColor(.blossom)]
    }

    var body: some View {
        if !reduceMotion {
            GeometryReader { proxy in
                ForEach(0..<24, id: \.self) { index in
                    let column = Double((index * 7) % 24) / 24
                    RoundedRectangle(cornerRadius: 2)
                        .fill(colors[index % colors.count])
                        .frame(width: 6, height: 10)
                        .rotationEffect(.degrees(fallen ? Double(index * 47 % 360) : 0))
                        .position(x: proxy.size.width * (0.04 + 0.92 * column),
                                  y: fallen ? proxy.size.height * (0.35 + 0.1 * Double(index % 5)) : -20)
                        .opacity(fallen ? 0 : 0.9)
                        .animation(.easeIn(duration: 1.8).delay(Double(index % 6) * 0.1), value: fallen)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear { fallen = true }
        }
    }
}

#if DEBUG
#Preview("Level up") {
    LevelUpSheet(kind: .levelUp(level: 3, newWordCount: 20)) {}
}

#Preview("Level up, Pop") {
    LevelUpSheet(kind: .levelUp(level: 3, newWordCount: 20)) {}.environment(\.theme, .pop)
}

#Preview("Level up, largest text") {
    LevelUpSheet(kind: .levelUp(level: 3, newWordCount: 1)) {}.dynamicTypeSize(.accessibility5)
}

#Preview("All unlocked, dark") {
    LevelUpSheet(kind: .allUnlocked(level: 10)) {}.preferredColorScheme(.dark)
}
#endif
