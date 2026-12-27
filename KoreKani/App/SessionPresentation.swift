import SwiftUI

/// The full-screen sessions (design §8: focus mode, no tab bar): lessons, reviews, the
/// placement test (R14) and the practice modes (R15, R26).
///
/// **Who owns the presentation state:** `RootView` alone. It holds the one `SessionKind?` that
/// drives `fullScreenCover(item:)`. Any view (Home, the level-up sheet) starts a session through
/// `@Environment(\.startSession)`: `startSession(.lessons)` / `startSession(.reviews)`. Home
/// keeps no presentation state of its own. `LessonFlowView` and `ReviewFlowView` end themselves
/// with `@Environment(\.dismiss)`; the model refreshes itself on every saved result, so nothing
/// has to be reported back to `RootView`.
enum SessionKind: String, Identifiable, Sendable {
    case lessons
    case reviews
    case placement
    case practiceRecent
    case practiceHarvested
    case practiceDifficult

    var id: String { rawValue }
}

/// Starts a session from anywhere below `RootView`. A no-op in previews.
struct StartSessionAction {
    let handler: @MainActor (SessionKind) -> Void

    @MainActor func callAsFunction(_ kind: SessionKind) {
        handler(kind)
    }
}

extension EnvironmentValues {
    @Entry var startSession = StartSessionAction { _ in }
}
