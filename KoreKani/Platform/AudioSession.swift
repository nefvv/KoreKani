import AVFoundation
import os

/// The one place that touches the shared audio session: speech lowers other audio (design §12), the
/// chimes only mix in and are heard in spite of the silent switch (R29.4). Everything runs on one
/// serial queue, because (de)activating the session can block for a while and the order matters.
final class AudioSessionControl: @unchecked Sendable {
    static let shared = AudioSessionControl()

    private static let logger = Logger(subsystem: "KoreKani", category: "AudioSession")
    private let queue = DispatchQueue(label: "KoreKani.AudioSession", qos: .userInitiated)
    // Only touched on `queue`.
    private var isSpeaking = false
    private var players: [URL: AVAudioPlayer] = [:]

    /// Lowers other audio while a word is spoken.
    func beginSpeech() {
        queue.async { [self] in
            isSpeaking = true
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
    func endSpeech() {
        queue.async { [self] in
            isSpeaking = false
            let playing = players.values.filter(\.isPlaying)
            do {
                try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            } catch {
                Self.logger.debug("Audio session deactivation: \(String(describing: error), privacy: .public)")
            }
            // Deactivating stops a chime that has just started; it goes on without lowering others.
            guard !playing.isEmpty else { return }
            mixWithOthers()
            playing.forEach { $0.play() }
        }
    }

    /// Plays a short sound file at media volume, also when the iPhone is muted. Music goes on.
    func playCue(at url: URL) {
        queue.async { [self] in
            guard let player = player(for: url) else { return }
            if !isSpeaking { mixWithOthers() }
            player.currentTime = 0
            player.play()
        }
    }

    /// Loads the files ahead, so the first sound of a session is not late.
    func prepareCues(at urls: [URL]) {
        queue.async { [self] in urls.forEach { _ = player(for: $0) } }
    }

    private func player(for url: URL) -> AVAudioPlayer? {
        if let known = players[url] { return known }
        guard let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
        players[url] = player
        return player
    }

    /// After speech the category would still lower other audio, so it is set before each chime.
    private func mixWithOthers() {
        let session = AVAudioSession.sharedInstance()
        guard session.category != .playback || session.categoryOptions != [.mixWithOthers] else { return }
        do {
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        } catch {
            Self.logger.error("Audio session category failed: \(String(describing: error), privacy: .public)")
        }
    }
}
