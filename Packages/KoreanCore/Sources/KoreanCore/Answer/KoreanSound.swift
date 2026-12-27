import Foundation

/// How a Korean word sounds, simplified: two words with the same key cannot be told apart by ear
/// (낮/낫/낯, 개/게, 같이/가치). Listening questions leave such words out (R25.3).
///
/// The rules cover the standard pronunciation inside a word: linking, ㅎ, neutral finals,
/// tensing, nasals and the merged vowels. The key is for comparing only, never for showing.
/// Where the rules are too broad, a word merely gets no listening question.
public enum KoreanSound {
    private struct Syllable {
        var initial: Character
        var medial: Character
        /// `nil`: no final consonant.
        var final: Character?
    }

    public static func key(_ korean: String) -> String {
        var syllables: [Syllable] = []
        for character in Hangul.syllables(korean) {
            guard let jamo = Hangul.decompose(character) else { continue }
            syllables.append(Syllable(initial: jamo.initialCharacter, medial: jamo.medialCharacter, final: jamo.finalCharacter))
        }
        for index in syllables.indices {
            if index + 1 < syllables.endIndex {
                var next = syllables[index + 1]
                join(&syllables[index], &next)
                syllables[index + 1] = next
            }
            syllables[index].final = syllables[index].final.map { neutralFinal[$0] ?? $0 }
            if index + 1 < syllables.endIndex {
                var next = syllables[index + 1]
                assimilate(&syllables[index], &next)
                syllables[index + 1] = next
            }
        }
        return syllables.enumerated().map { index, syllable in
            let vowel = mergedVowel(syllable, isFirst: index == 0)
            return "\(syllable.initial)\(vowel)\(syllable.final.map(String.init) ?? "")"
        }.joined(separator: ".")
    }

    /// The IDs of the items that sound like another item of `items`, homographs included.
    public static func soundAlikes(in items: [ContentItem]) -> Set<String> {
        let groups = Dictionary(grouping: items) { key($0.korean) }
        return Set(groups.values.filter { $0.count > 1 }.joined().map(\.id))
    }

    // MARK: - Rules

    /// Before the final is reduced: linking to a vowel and everything ㅎ does.
    private static func join(_ first: inout Syllable, _ next: inout Syllable) {
        guard let final = first.final else { return }
        if next.initial == "ㅇ" {
            guard final != "ㅇ" else { return }
            let (stays, moves) = linking[final] ?? (nil, final)
            first.final = stays
            if let moves { next.initial = palatal(moves, before: next.medial) }
        } else if next.initial == "ㅎ", let (stays, moves) = aspirated[final] {
            first.final = stays
            next.initial = moves == "ㅌ" && final == "ㄷ" ? palatal(moves, before: next.medial) : moves
        } else if let stays = finalsWithH[final] {
            if let strong = ["ㄱ": "ㅋ", "ㄷ": "ㅌ", "ㅈ": "ㅊ"][next.initial] as Character? {
                first.final = stays
                next.initial = strong
            } else if next.initial == "ㅅ" {
                first.final = stays
                next.initial = "ㅆ"
            }
        }
    }

    /// ㄷ and ㅌ before 이 and 히: 같이 = 가치, 닫히다 = 다치다.
    private static func palatal(_ consonant: Character, before vowel: Character) -> Character {
        guard vowel == "ㅣ" || vowel == "ㅕ" else { return consonant }
        switch consonant {
        case "ㄷ": return "ㅈ"
        case "ㅌ": return "ㅊ"
        default: return consonant
        }
    }

    /// After the final is reduced to one of ㄱㄴㄷㄹㅁㅂㅇ: nasals, ㄹ and tensing.
    private static func assimilate(_ first: inout Syllable, _ next: inout Syllable) {
        guard let final = first.final else { return }
        let nasal: [Character: Character] = ["ㄱ": "ㅇ", "ㄷ": "ㄴ", "ㅂ": "ㅁ"]
        switch (final, next.initial) {
        case ("ㄱ", "ㄴ"), ("ㄱ", "ㅁ"), ("ㄷ", "ㄴ"), ("ㄷ", "ㅁ"), ("ㅂ", "ㄴ"), ("ㅂ", "ㅁ"):
            first.final = nasal[final]
        case ("ㄱ", "ㄹ"), ("ㄷ", "ㄹ"), ("ㅂ", "ㄹ"):
            first.final = nasal[final]
            next.initial = "ㄴ"
        case ("ㅁ", "ㄹ"), ("ㅇ", "ㄹ"):
            next.initial = "ㄴ"
        case ("ㄴ", "ㄹ"):
            first.final = "ㄹ"
        case ("ㄹ", "ㄴ"):
            next.initial = "ㄹ"
        case ("ㄱ", _), ("ㄷ", _), ("ㅂ", _):
            next.initial = tense[next.initial] ?? next.initial
        default:
            break
        }
    }

    private static func mergedVowel(_ syllable: Syllable, isFirst: Bool) -> Character {
        let hasConsonant = syllable.initial != "ㅇ"
        switch syllable.medial {
        case "ㅐ": return "ㅔ"
        case "ㅒ", "ㅖ": return hasConsonant && syllable.initial != "ㄹ" ? "ㅔ" : "ㅖ"
        case "ㅙ", "ㅚ": return "ㅞ"
        case "ㅢ": return hasConsonant || !isFirst ? "ㅣ" : "ㅢ"
        case "ㅕ": return "ㅈㅉㅊ".contains(syllable.initial) ? "ㅓ" : "ㅕ"
        default: return syllable.medial
        }
    }

    /// Finals before a vowel: what stays and what moves over. Finals not listed move as a whole.
    private static let linking: [Character: (Character?, Character?)] = [
        "ㅎ": (nil, nil), "ㄶ": (nil, "ㄴ"), "ㅀ": (nil, "ㄹ"),
        "ㄳ": ("ㄱ", "ㅆ"), "ㄵ": ("ㄴ", "ㅈ"), "ㄺ": ("ㄹ", "ㄱ"), "ㄻ": ("ㄹ", "ㅁ"), "ㄼ": ("ㄹ", "ㅂ"),
        "ㄽ": ("ㄹ", "ㅆ"), "ㄾ": ("ㄹ", "ㅌ"), "ㄿ": ("ㄹ", "ㅍ"), "ㅄ": ("ㅂ", "ㅆ"),
    ]

    /// Finals before ㅎ: what stays and the strong consonant the two become.
    private static let aspirated: [Character: (Character?, Character)] = [
        "ㄱ": (nil, "ㅋ"), "ㄲ": (nil, "ㅋ"), "ㅋ": (nil, "ㅋ"), "ㄺ": ("ㄹ", "ㅋ"),
        "ㄷ": (nil, "ㅌ"), "ㅅ": (nil, "ㅌ"), "ㅆ": (nil, "ㅌ"), "ㅊ": (nil, "ㅌ"), "ㅌ": (nil, "ㅌ"),
        "ㅈ": (nil, "ㅊ"), "ㄵ": ("ㄴ", "ㅊ"), "ㅂ": (nil, "ㅍ"), "ㅍ": (nil, "ㅍ"), "ㄼ": ("ㄹ", "ㅍ"),
    ]

    /// Finals that contain ㅎ and what is left of them before a strong consonant.
    private static let finalsWithH: [Character: Character?] = ["ㅎ": nil, "ㄶ": "ㄴ", "ㅀ": "ㄹ"]

    private static let neutralFinal: [Character: Character] = [
        "ㄲ": "ㄱ", "ㅋ": "ㄱ", "ㄳ": "ㄱ", "ㄺ": "ㄱ", "ㄵ": "ㄴ", "ㄶ": "ㄴ",
        "ㅅ": "ㄷ", "ㅆ": "ㄷ", "ㅈ": "ㄷ", "ㅊ": "ㄷ", "ㅌ": "ㄷ", "ㅎ": "ㄷ",
        "ㄼ": "ㄹ", "ㄽ": "ㄹ", "ㄾ": "ㄹ", "ㅀ": "ㄹ", "ㄻ": "ㅁ", "ㅍ": "ㅂ", "ㅄ": "ㅂ", "ㄿ": "ㅂ",
    ]

    private static let tense: [Character: Character] = ["ㄱ": "ㄲ", "ㄷ": "ㄸ", "ㅂ": "ㅃ", "ㅅ": "ㅆ", "ㅈ": "ㅉ"]
}
