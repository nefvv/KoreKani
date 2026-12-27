import Foundation

/// The "Stimme" setting (R19.1). Raw values are stored in `UserDefaults`.
enum VoicePreference: String, CaseIterable, Sendable {
    /// Each spoken word randomly uses the female or the male voice (default).
    case alternating
    case female
    case male
}

/// A voice's gender as far as the system tells (`AVSpeechSynthesisVoice.gender`).
enum VoiceGender: Sendable, Equatable {
    case female, male, unspecified
}

/// A voice's quality; later cases are better (`AVSpeechSynthesisVoice.quality`).
enum VoiceQuality: Int, Sendable, Comparable {
    /// `synthetic`: the robotic Eloquence voices, below every recorded voice.
    case synthetic = -1
    case standard = 0, enhanced, premium

    static func < (lhs: VoiceQuality, rhs: VoiceQuality) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// The Eloquence voices (Eddy, Reed, Flo, …) come with the system in Korean too, but report no
/// gender. They are the only male Korean voices on many devices, so without this table "Männlich"
/// silently fell back to the female voice (findings 4).
enum EloquenceVoice {
    static func isEloquence(_ id: String) -> Bool { id.contains(".eloquence.") }

    /// The gender by the voice's name, the last part of `com.apple.eloquence.ko-KR.Eddy`.
    static func gender(ofID id: String) -> VoiceGender {
        guard isEloquence(id), let name = id.split(separator: ".").last else { return .unspecified }
        switch name.lowercased() {
        case "eddy", "reed", "rocko", "grandpa": return .male
        case "flo", "sandy", "shelley", "grandma": return .female
        default: return .unspecified
        }
    }
}

/// An installed voice as a plain value, so the choice logic needs no AVFoundation.
struct VoiceOption: Sendable, Equatable {
    let id: String
    let gender: VoiceGender
    let quality: VoiceQuality
}

/// Chooses which installed voice speaks the next word (R19, design §12). Pure: the random
/// choice for `.alternating` comes from the injected generator.
struct VoicePicker: Sendable, Equatable {
    /// The best female voice. A voice without a gender tag counts as female when no voice is tagged
    /// female (the default ko-KR voice often is untagged).
    let femaleID: String?
    /// The best male voice; nil when none is installed.
    let maleID: String?

    init(voices: [VoiceOption]) {
        func best(_ gender: VoiceGender) -> String? {
            // Strictly better wins, so the earliest voice stays on ties.
            var result: VoiceOption?
            for voice in voices where voice.gender == gender {
                if let current = result, current.quality >= voice.quality { continue }
                result = voice
            }
            return result?.id
        }
        femaleID = best(.female) ?? best(.unspecified)
        maleID = best(.male)
    }

    var hasMaleVoice: Bool { maleID != nil }
    var isEmpty: Bool { femaleID == nil && maleID == nil }

    /// The voice id for the next word; nil when no voice is installed. Without a male voice it is
    /// always the female one (R19.2); with only male voices, that one.
    func voiceID(for preference: VoicePreference, using generator: inout some RandomNumberGenerator) -> String? {
        switch (femaleID, maleID) {
        case let (female?, male?):
            switch preference {
            case .female: return female
            case .male: return male
            case .alternating: return Bool.random(using: &generator) ? female : male
            }
        case let (female?, nil): return female
        case let (nil, male?): return male
        case (nil, nil): return nil
        }
    }
}
