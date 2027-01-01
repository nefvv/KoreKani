import AVFoundation
import KoreanCore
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
    /// Speaks a sample with the best voice of `gender`, whatever the "Stimme" setting says (R19.4).
    func speak(_ korean: String, as gender: VoiceGender)
    /// The installed Korean voices (R19.2, R19.4). Looks them up off the main thread, so call it from a
    /// task, not per render.
    func installedVoices() async -> VoicePicker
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
        // A voice was downloaded or removed in the iOS settings while the app runs.
        Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: AVSpeechSynthesizer.availableVoicesDidChangeNotification).map({ _ in () }) {
                await self?.reloadVoices()
            }
        }
    }

    var isAvailable: Bool {
        if let picker { return !picker.isEmpty }
        return koreanVoice != nil
    }

    func installedVoices() async -> VoicePicker {
        await reloadVoices()
    }

    /// Reads the installed voices off the main thread and keeps the result.
    @discardableResult
    private func reloadVoices() async -> VoicePicker {
        let loaded = await Task.detached(priority: .userInitiated) { Self.systemVoices() }.value
        picker = loaded
        voiceObjects = [:]
        return loaded
    }

    nonisolated private static func systemVoices() -> VoicePicker {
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
                return VoiceOption(id: voice.identifier, name: voice.name, gender: gender, quality: quality)
            }
        return VoicePicker(voices: voices)
    }

    /// The voice for the next word: the picker's choice once the lookup finished, else the default.
    private func nextVoice() -> AVSpeechSynthesisVoice? {
        // One draw from the injected source seeds this word's choice.
        var choice = SeededGenerator(seed: random.next())
        return picker?.voiceID(for: preference(), using: &choice).flatMap(voiceObject) ?? koreanVoice
    }

    private func voiceObject(id: String) -> AVSpeechSynthesisVoice? {
        if let known = voiceObjects[id] { return known }
        let found = AVSpeechSynthesisVoice(identifier: id)
        voiceObjects[id] = found
        return found
    }

    private var koreanVoice: AVSpeechSynthesisVoice? {
        if voice == nil { voice = AVSpeechSynthesisVoice(language: "ko-KR") }
        return voice
    }

    func speak(_ korean: String) {
        guard let voice = nextVoice() else { return }
        speak(korean, with: voice)
    }

    func speak(_ korean: String, as gender: VoiceGender) {
        let option = gender == .male ? picker?.male : picker?.female
        guard let voice = option.flatMap({ voiceObject(id: $0.id) }) ?? koreanVoice else { return }
        speak(korean, with: voice)
    }

    private func speak(_ korean: String, with voice: AVSpeechSynthesisVoice) {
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

    /// The utterance starts right away; if the session is not active yet, speech still plays through
    /// the synthesizer and ducking follows a moment later.
    private func activateSession() {
        sessionIsActive = true
        AudioSessionControl.shared.beginSpeech()
    }

    private func deactivateSession() {
        guard sessionIsActive else { return }
        sessionIsActive = false
        AudioSessionControl.shared.endSpeech()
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
    func speak(_ korean: String, as gender: VoiceGender) { SystemPronouncer.shared.speak(korean, as: gender) }
    func installedVoices() async -> VoicePicker { await SystemPronouncer.shared.installedVoices() }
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
    var voices = VoicePicker(voices: [
        VoiceOption(id: "yuna", name: "Yuna", gender: .female, quality: .standard),
        VoiceOption(id: "eddy", name: "Eddy", gender: .male, quality: .synthetic)
    ])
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

    func speak(_ korean: String, as gender: VoiceGender) { speak(korean) }

    func installedVoices() async -> VoicePicker { voices }
}
#endif
