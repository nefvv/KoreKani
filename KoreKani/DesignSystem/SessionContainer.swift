import SwiftUI

/// The focus-mode frame of lessons and reviews (design §8): its own `NavigationStack`, an "X"
/// (end) at the top left and a thin progress bar with Kani at the top. Used inside the full-screen
/// cover, so there is no tab bar. A lightning button at the top right turns speed mode on and
/// off (R18.1); it reads `AppModel.settings.speedMode`, so the model must be in the environment.
/// With `onWrapUp` set, "Letzte 10" stands next to it (R5.12, reviews and practice).
struct SessionContainer<Content: View>: View {
    /// 0…1.
    let progress: Double
    /// The "X": the flow decides whether to confirm, save or just close.
    let onEnd: () -> Void
    /// "Letzte 10"; nil hides the button.
    let onWrapUp: (() -> Void)?
    /// How the mascot on the progress bar looks (R30.1).
    let mood: MascotMood
    /// Games have no speed mode.
    let showsSpeedMode: Bool
    private let content: Content
    @Environment(\.pronouncer) private var pronouncer
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme

    init(
        progress: Double, onEnd: @escaping () -> Void, onWrapUp: (() -> Void)? = nil,
        mood: MascotMood = .idle, showsSpeedMode: Bool = true, @ViewBuilder content: () -> Content
    ) {
        self.progress = progress
        self.onEnd = onEnd
        self.onWrapUp = onWrapUp
        self.mood = mood
        self.showsSpeedMode = showsSpeedMode
        self.content = content()
    }

    var body: some View {
        NavigationStack {
            content
                .themedScreen()
                // A bar with a hard edge, not an inset: scrolled text must not show through behind Kani.
                .scrollEdgeEffectStyle(.hard, for: .top)
                .safeAreaBar(edge: .top, spacing: 0) {
                    ThemeProgressBar(fraction: progress, height: 8, mascot: mood)
                        .padding(.horizontal)
                        .accessibilityHidden(true)
                }
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(action: onEnd) {
                            Label {
                                Text("common.end")
                            } icon: {
                                Image(systemName: "xmark")
                            }
                        }
                    }
                    if let onWrapUp {
                        ToolbarItem(placement: .primaryAction) {
                            Button(action: onWrapUp) { Text("common.wrapup") }
                                .accessibilityHint(Text("common.wrapup.hint"))
                                .accessibilityIdentifier("wrap-up-button")
                        }
                    }
                    if showsSpeedMode {
                        ToolbarItem(placement: .primaryAction) {
                            SpeedModeButton(isOn: Bindable(model.settings).speedMode)
                        }
                    }
                }
        }
        // Closing a lesson or review stops speech (R16.4).
        .onDisappear { pronouncer.stop() }
    }
}

/// The lightning toggle of the session top bar: `bolt` off, `bolt.fill` on; VoiceOver "Schnellmodus", "An"/"Aus".
struct SpeedModeButton: View {
    @Binding var isOn: Bool
    @Environment(\.theme) private var theme
    @Environment(\.feedbackPlayer) private var feedbackPlayer

    var body: some View {
        Button {
            isOn.toggle()
            feedbackPlayer.play(.tap)
        } label: {
            Label {
                Text("common.speedmode")
            } icon: {
                Image(systemName: isOn ? "bolt.fill" : "bolt")
            }
        }
        .tint(isOn ? theme.warning : nil)
        .accessibilityValue(isOn ? Text("common.on") : Text("common.off"))
    }
}

#if DEBUG
#Preview("Session top bar, speed mode off") {
    SessionContainer(progress: 0.4, onEnd: {}) {
        Color.clear
    }
    .appEnvironment(AppModel.firstLaunch)
}

#Preview("Session top bar, Letzte 10") {
    SessionContainer(progress: 0.2, onEnd: {}, onWrapUp: {}) {
        Color.clear
    }
    .appEnvironment(AppModel.firstLaunch)
}

#Preview("Session top bar, speed mode on") {
    let model = AppModel.firstLaunch
    model.settings.speedMode = true
    return SessionContainer(progress: 0.4, onEnd: {}) {
        Color.clear
    }
    .appEnvironment(model)
}
#endif
