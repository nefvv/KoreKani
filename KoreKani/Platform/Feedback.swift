import AudioToolbox
import SwiftUI
import UIKit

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

    /// The file name (without ".wav") in the bundle, written by `scripts/sounds/make_sounds.py`.
    var soundName: String { "cue-\(rawValue)" }
    var soundURL: URL? { Bundle.main.url(forResource: soundName, withExtension: "wav") }
}

/// Plays a cue as sound and vibration, each only when its setting is on.
@MainActor
protocol FeedbackPlaying: AnyObject, Sendable {
    func play(_ cue: FeedbackCue)
}

/// Two ways to sound (design §22): by default through `AudioSessionControl`, which is heard on a muted
/// iPhone too (R29.4); without that setting as system sounds, which follow the silent switch.
/// Both mix with music. Nothing is loaded before the first cue, so creating it costs the launch nothing.
@MainActor
final class SystemFeedback: FeedbackPlaying {
    static let shared = SystemFeedback()
    var playsSounds = true
    /// Sounds are heard although the iPhone is muted.
    var playsWhenMuted = true
    var vibrates = true

    private var hasPrepared = false
    private var soundIDs: [FeedbackCue: SystemSoundID] = [:]
    private lazy var notification = UINotificationFeedbackGenerator()
    private lazy var impact = UIImpactFeedbackGenerator(style: .light)

    func play(_ cue: FeedbackCue) {
        if playsSounds { sound(cue) }
        if vibrates { vibrate(cue) }
    }

    private func sound(_ cue: FeedbackCue) {
        guard playsWhenMuted else {
            if let id = soundID(for: cue) { AudioServicesPlaySystemSound(id) }
            return
        }
        guard let url = cue.soundURL else { return }
        AudioSessionControl.shared.playCue(at: url)
        if !hasPrepared {
            hasPrepared = true
            AudioSessionControl.shared.prepareCues(at: FeedbackCue.allCases.compactMap(\.soundURL))
        }
    }

    private func soundID(for cue: FeedbackCue) -> SystemSoundID? {
        if let id = soundIDs[cue] { return id }
        guard let url = cue.soundURL else { return nil }
        var id: SystemSoundID = 0
        guard AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError else { return nil }
        var isUISound: UInt32 = 1
        AudioServicesSetProperty(
            kAudioServicesPropertyIsUISound,
            UInt32(MemoryLayout<SystemSoundID>.size), &id,
            UInt32(MemoryLayout<UInt32>.size), &isUISound
        )
        soundIDs[cue] = id
        return id
    }

    /// `prepare()` afterwards keeps the Taptic Engine warm for the next cue.
    private func vibrate(_ cue: FeedbackCue) {
        switch cue {
        case .tap:
            impact.impactOccurred()
            impact.prepare()
            return
        case .correct, .finish, .levelUp: notification.notificationOccurred(.success)
        case .wrong: notification.notificationOccurred(.error)
        case .retry: notification.notificationOccurred(.warning)
        }
        notification.prepare()
    }
}

#if DEBUG
/// Records the cues instead of playing them; for previews and tests.
@MainActor
final class RecordingFeedback: FeedbackPlaying {
    private(set) var cues: [FeedbackCue] = []

    func play(_ cue: FeedbackCue) {
        cues.append(cue)
    }
}
#endif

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
