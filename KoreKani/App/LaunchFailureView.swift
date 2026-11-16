import SwiftUI

/// Shown instead of the app when the bundled content or the progress store cannot be loaded.
/// Plain on purpose: there is nothing the learner can do but restart.
struct LaunchFailureView: View {
    /// The technical reason; not localized, for support only.
    let detail: String

    var body: some View {
        ContentUnavailableView {
            Label {
                Text("failure.title")
            } icon: {
                Image(systemName: "exclamationmark.triangle")
            }
        } description: {
            VStack(spacing: 8) {
                Text("failure.message")
                Text(verbatim: detail).font(.caption).foregroundStyle(.tertiary)
            }
        }
    }
}

#if DEBUG
#Preview {
    LaunchFailureView(detail: "ContentError.missingManifest")
}
#endif
