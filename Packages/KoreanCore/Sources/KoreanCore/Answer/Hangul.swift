import Foundation

/// Hangul utilities (design §7.3).
public enum Hangul {
    /// The parts of one precomposed syllable, as indices into the jamo tables below.
    public struct Jamo: Sendable, Equatable {
        /// 0…18
        public let initial: Int
        /// 0…20
        public let medial: Int
        /// 0…27, 0 = no final consonant
        public let final: Int

        public init(initial: Int, medial: Int, final: Int) {
            self.initial = initial
            self.medial = medial
            self.final = final
        }

        /// The initial consonant as a compatibility jamo, e.g. "ㄱ".
        public var initialCharacter: Character { Hangul.initials[initial] }
        /// The vowel as a compatibility jamo, e.g. "ㅏ".
        public var medialCharacter: Character { Hangul.medials[medial] }
        /// The final consonant as a compatibility jamo, e.g. "ㄺ"; `nil` when there is none.
        public var finalCharacter: Character? { final == 0 ? nil : Hangul.finals[final] }
    }

    /// The 19 initial consonants in Unicode order, as compatibility jamo (ㄱ ㄲ ㄴ …).
    public static let initials: [Character] = Array("ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ")
    /// The 21 vowels in Unicode order (ㅏ ㅐ ㅑ …).
    public static let medials: [Character] = Array("ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅘㅙㅚㅛㅜㅝㅞㅟㅠㅡㅢㅣ")
    /// The 28 finals in Unicode order; index 0 is a placeholder for "no final".
    public static let finals: [Character] = Array(" ㄱㄲㄳㄴㄵㄶㄷㄹㄺㄻㄼㄽㄾㄿㅀㅁㅂㅄㅅㅆㅇㅈㅊㅋㅌㅍㅎ")

    /// A precomposed Hangul syllable, U+AC00 … U+D7A3 (a single scalar).
    public static func isHangulSyllable(_ character: Character) -> Bool {
        let scalars = character.unicodeScalars
        guard scalars.count == 1, let scalar = scalars.first else { return false }
        return (0xAC00...0xD7A3).contains(scalar.value)
    }

    /// `s = scalar - 0xAC00; initial = s / 588; medial = (s % 588) / 28; final = s % 28`.
    /// `nil` when the character is not a precomposed syllable.
    public static func decompose(_ character: Character) -> Jamo? {
        guard isHangulSyllable(character), let scalar = character.unicodeScalars.first else { return nil }
        let offset = Int(scalar.value) - 0xAC00
        return Jamo(initial: offset / 588, medial: (offset % 588) / 28, final: offset % 28)
    }

    /// True when the string contains a Latin letter (A–Z, a–z, and accented Latin letters like ä, ß).
    public static func containsLatin(_ string: String) -> Bool {
        string.unicodeScalars.contains { scalar in
            switch scalar.value {
            case 0x41...0x5A, 0x61...0x7A: true
            case 0xD7, 0xF7: false
            case 0xC0...0x24F: true
            default: false
            }
        }
    }

    /// True when the string contains any Hangul: precomposed syllables or single jamo
    /// (U+1100–U+11FF, U+3130–U+318F, U+A960–U+A97F, U+D7B0–U+D7FF).
    public static func containsHangul(_ string: String) -> Bool {
        string.unicodeScalars.contains { scalar in
            switch scalar.value {
            case 0x1100...0x11FF, 0x3130...0x318F, 0xA960...0xA97F, 0xAC00...0xD7A3, 0xD7B0...0xD7FF: true
            default: false
            }
        }
    }

    /// True when the string is not empty and consists only of precomposed Hangul syllables and
    /// spaces, and is in NFC (content rule V4).
    public static func isHangulSyllablesAndSpaces(_ string: String) -> Bool {
        !string.isEmpty
            && string == string.precomposedStringWithCanonicalMapping
            && string.allSatisfy { $0 == " " || isHangulSyllable($0) }
    }

    /// The characters of the NFC form of `string` without whitespace, in order. For a Korean word
    /// these are its syllables: "안녕하세요" → [안, 녕, 하, 세, 요].
    public static func syllables(_ string: String) -> [Character] {
        string.precomposedStringWithCanonicalMapping.filter { !$0.isWhitespace }.map { $0 }
    }
}
