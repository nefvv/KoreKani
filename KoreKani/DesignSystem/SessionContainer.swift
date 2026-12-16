import SwiftUI

/// The focus-mode frame of lessons and reviews (design §8): its own `NavigationStack`, an "X"
/// (end) at the top left and a thin progress bar at the top. Used inside the full-screen
/// cover, so there is no tab bar.
struct SessionContainer<Content: View>: View {
    /// 0…1.
    let progress: Double
    /// The "X": the flow decides whether to confirm, save or just close.
    let onEnd: () -> Void
    private let content: Content
    @Environment(\.pronouncer) private var pronouncer

    init(progress: Double, onEnd: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.progress = progress
        self.onEnd = onEnd
        self.content = content()
    }

    var body: some View {
        NavigationStack {
            content
                .safeAreaInset(edge: .top, spacing: 0) {
                    ProgressView(value: min(max(progress, 0), 1))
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
                }
        }
        // Closing a lesson or review stops speech (R16.4).
        .onDisappear { pronouncer.stop() }
    }
}
