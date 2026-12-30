import SwiftUI

/// The moments that sound and vibrate (R29).
enum FeedbackCue: String, CaseIterable, Sendable {
    /// Right answer, typo included.
    case correct
    /// Wrong answer.
    case wrong
    /// Not judged, try again (wrong keyboard, other word).
    case retry
    /// A tap on a tile, an answer or a letter.
    case tap
    /// A session or a game is finished.
    case finish
    /// A new level.
    case levelUp
}

/// Plays a cue as sound and vibration, each only when its setting is on.
@MainActor
protocol FeedbackPlaying: AnyObject, Sendable {
    func play(_ cue: FeedbackCue)
}

@MainActor
final class SystemFeedback: FeedbackPlaying {
    static let shared = SystemFeedback()
    var playsSounds = true
    var vibrates = true

    func play(_ cue: FeedbackCue) {}
}

private struct FeedbackPlayerKey: @preconcurrency EnvironmentKey {
    @MainActor static let defaultValue: any FeedbackPlaying = SystemFeedback.shared
}

extension EnvironmentValues {
    /// The one way to give a sound or a vibration: `feedbackPlayer.play(.correct)`.
    var feedbackPlayer: any FeedbackPlaying {
        get { self[FeedbackPlayerKey.self] }
        set { self[FeedbackPlayerKey.self] = newValue }
    }
}
