import AVFoundation
import KoreanCore
import os
import SwiftUI

/// Speaks Korean text with the system voice (R16, design §12). Views reach it through
/// `@Environment(\.pronouncer)`; it holds no progress state. `Sendable` (every conformer is
/// main-actor isolated) so the environment can keep one default instance.
@MainActor
protocol Pronouncing: AnyObject, Sendable {
    /// A ko-KR voice exists on this device. Without one no speaker button is shown (R16.1).
    var isAvailable: Bool { get }
    /// Speaks `korean`; stops what is being spoken first (R16.4).
    func speak(_ korean: String)
    func stop()
    /// Whether a male Korean voice is installed (R19.2, for the Settings footer). Looks the voices
    /// up off the main thread, so call it from a task, not per render.
    func hasMaleVoice() async -> Bool
}

/// The decision "speak this item's Korean word now?" for auto-play (R16.3): only with the setting
/// on and a voice available, and always the Korean word, never the meaning.
@MainActor
enum PronunciationAutoPlay {
    /// When a question speaks: as its prompt appears, or as its feedback appears.
    enum Moment: Sendable { case prompt, feedback }

    /// A Meaning question shows the Korean word as its prompt, so it is spoken then; a Recall
    /// question's Korean word is the answer, so it is spoken only in the feedback (R16.3).
    static func speaks(facet: Facet, at moment: Moment) -> Bool {
        switch (facet, moment) {
        case (.meaning, .prompt), (.recall, .feedback): true
        case (.meaning, .feedback), (.recall, .prompt): false
        }
    }

    /// Auto-play for a question at `moment`.
    /// - Returns: whether something was spoken.
    @discardableResult
    static func speak(_ item: ContentItem, facet: Facet, at moment: Moment, enabled: Bool, with pronouncer: any Pronouncing) -> Bool {
        guard speaks(facet: facet, at: moment) else { return false }
        return speak(item, enabled: enabled, with: pronouncer)
    }

    /// - Returns: whether something was spoken.
    @discardableResult
    static func speak(_ item: ContentItem, enabled: Bool, with pronouncer: any Pronouncing) -> Bool {
        guard enabled, pronouncer.isAvailable else { return false }
        pronouncer.speak(item.korean)
        return true
    }
}

/// `AVSpeechSynthesizer` with the ko-KR voice, a slightly slower rate, and an audio session that
/// lowers other audio while speaking (`.playback`, `.spokenAudio`, `.duckOthers`) and gives it
/// back (`.notifyOthersOnDeactivation`) when the last utterance finishes or is stopped.
@MainActor
final class SystemPronouncer: NSObject, Pronouncing {
    static let shared = SystemPronouncer(random: SystemRandomNumberGenerator())

    nonisolated private static let logger = Logger(subsystem: "KoreKani", category: "Pronouncer")
    /// Activating and deactivating the audio session can block for a while; the system warns
    /// against doing it on the main thread. One serial queue keeps activate/deactivate in order.
    nonisolated private static let sessionQueue = DispatchQueue(label: "KoreKani.Pronouncer.session", qos: .userInitiated)

    private let synthesizer = AVSpeechSynthesizer()
    /// The ko-KR voice once found. Looked up again while there is none: a voice can be
    /// downloaded while the app runs.
    private var voice: AVSpeechSynthesisVoice?
    /// The installed ko-KR voices, looked up once off the main thread (the lookup is slow IPC).
    /// Until it arrives, `speak` uses the system's default ko-KR voice.
    private var picker: VoicePicker?
    private var voiceObjects: [String: AVSpeechSynthesisVoice] = [:]
    /// Gives the "Stimme" setting (R19.1); set by the app root, `.alternating` until then.
    var preference: @MainActor () -> VoicePreference = { .alternating }
    /// Injected so tests and the composition root decide the randomness of `.alternating`.
    private var random: any RandomNumberGenerator
    /// The utterance whose end gives the audio session back; callbacks of replaced ones are
    /// ignored. Held strongly so a new utterance can never get its identity while it is current.
    private var current: AVSpeechUtterance?
    /// This pronouncer activated the audio session (other audio is lowered).
    private var sessionIsActive = false

    init(random: any RandomNumberGenerator) {
        self.random = random
        super.init()
        synthesizer.delegate = self
        Task { await reloadVoices() }
    }

    var isAvailable: Bool {
        if let picker { return !picker.isEmpty }
        return koreanVoice != nil
    }

    func hasMaleVoice() async -> Bool {
        await reloadVoices().hasMaleVoice
    }

    /// Reads the installed voices off the main thread and keeps the result.
    @discardableResult
    private func reloadVoices() async -> VoicePicker {
        let loaded = await Task.detached(priority: .userInitiated) { Self.installedVoices() }.value
        picker = loaded
        return loaded
    }

    nonisolated private static func installedVoices() -> VoicePicker {
        let voices = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language == "ko-KR" }
            .map { voice in
                let gender: VoiceGender
                switch voice.gender {
                case .female: gender = .female
                case .male: gender = .male
                default: gender = EloquenceVoice.gender(ofID: voice.identifier)
                }
                let quality: VoiceQuality
                switch voice.quality {
                case .premium: quality = .premium
                case .enhanced: quality = .enhanced
                default: quality = EloquenceVoice.isEloquence(voice.identifier) ? .synthetic : .standard
                }
                return VoiceOption(id: voice.identifier, gender: gender, quality: quality)
            }
        return VoicePicker(voices: voices)
    }

    /// The voice for the next word: the picker's choice once the lookup finished, else the default.
    private func nextVoice() -> AVSpeechSynthesisVoice? {
        // One draw from the injected source seeds this word's choice.
        var choice = SeededGenerator(seed: random.next())
        if let picker, let id = picker.voiceID(for: preference(), using: &choice) {
            if let known = voiceObjects[id] { return known }
            if let found = AVSpeechSynthesisVoice(identifier: id) {
                voiceObjects[id] = found
                return found
            }
        }
        return koreanVoice
    }

    private var koreanVoice: AVSpeechSynthesisVoice? {
        if voice == nil { voice = AVSpeechSynthesisVoice(language: "ko-KR") }
        return voice
    }

    func speak(_ korean: String) {
        guard let voice = nextVoice() else { return }
        // The replaced utterance's cancel callback no longer matches `current`, so the session
        // stays active for the new one.
        synthesizer.stopSpeaking(at: .immediate)
        activateSession()
        let utterance = AVSpeechUtterance(string: korean)
        utterance.voice = voice
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.85
        current = utterance
        synthesizer.speak(utterance)
    }

    func stop() {
        guard current != nil || sessionIsActive else { return }
        current = nil
        synthesizer.stopSpeaking(at: .immediate)
        deactivateSession()
    }

    private func ended(_ id: ObjectIdentifier) {
        guard let current, ObjectIdentifier(current) == id else { return }
        self.current = nil
        deactivateSession()
    }

    /// Off the main thread (see `sessionQueue`). The utterance starts right away; if the session is
    /// not active yet, speech still plays through the synthesizer and ducking follows a moment later.
    private func activateSession() {
        sessionIsActive = true
        Self.sessionQueue.async {
            let session = AVAudioSession.sharedInstance()
            do {
                try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
                try session.setActive(true)
            } catch {
                // Speech still plays through the synthesizer's own session; only ducking is lost.
                Self.logger.error("Audio session activation failed: \(String(describing: error), privacy: .public)")
            }
        }
    }

    /// Gives other audio back. Deactivating right after `stopSpeaking(at: .immediate)` may report
    /// "busy" while the synthesizer winds down; the session is deactivated all the same.
    private func deactivateSession() {
        guard sessionIsActive else { return }
        sessionIsActive = false
        Self.sessionQueue.async {
            do {
                try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            } catch {
                Self.logger.debug("Audio session deactivation: \(String(describing: error), privacy: .public)")
            }
        }
    }
}

extension SystemPronouncer: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.ended(id) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.ended(id) }
    }
}

/// The environment default: forwards to `SystemPronouncer.shared`. Its initializer needs no
/// actor, so SwiftUI may build the default anywhere without a main-actor assumption that could
/// trap; the system pronouncer itself is only touched from the main actor, on first use.
@MainActor
private final class SharedSystemPronouncer: Pronouncing {
    nonisolated init() {}

    var isAvailable: Bool { SystemPronouncer.shared.isAvailable }
    func speak(_ korean: String) { SystemPronouncer.shared.speak(korean) }
    func stop() { SystemPronouncer.shared.stop() }
    func hasMaleVoice() async -> Bool { await SystemPronouncer.shared.hasMaleVoice() }
}

private struct PronouncerKey: EnvironmentKey {
    static let defaultValue: any Pronouncing = SharedSystemPronouncer()
}

extension EnvironmentValues {
    var pronouncer: any Pronouncing {
        get { self[PronouncerKey.self] }
        set { self[PronouncerKey.self] = newValue }
    }
}

#if DEBUG
/// Records what would be spoken; for previews and tests (no audio).
@MainActor
final class RecordingPronouncer: Pronouncing {
    var isAvailable: Bool
    var maleVoiceInstalled = true
    private(set) var spoken: [String] = []
    private(set) var stopCount = 0

    init(isAvailable: Bool = true) {
        self.isAvailable = isAvailable
    }

    func speak(_ korean: String) {
        spoken.append(korean)
    }

    func stop() {
        stopCount += 1
    }

    func hasMaleVoice() async -> Bool { maleVoiceInstalled }
}
#endif
