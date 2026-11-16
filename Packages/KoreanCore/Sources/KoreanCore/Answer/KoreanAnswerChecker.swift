import Foundation

public enum KoreanCheckResult: Sendable, Equatable {
    case correct
    /// `diff` holds the syllable positions that differ from the correct answer when both have
    /// the same number of syllables, otherwise `nil` (R6.7). Positions are indices into
    /// `Hangul.syllables(item.korean)`.
    case wrong(diff: [Int]?)
    /// The input contains Latin letters (R6.5).
    case wrongScript
    /// The input is the Korean form of another unlocked item that shares a meaning (R6.6).
    /// `hint` is the asked item's recall prompt (`recallHint ?? primary`).
    case otherItem(hint: String)
}

/// One character of a Korean word, marked when it differs from what the learner answered.
public struct MarkedCharacter: Sendable, Equatable {
    public let character: Character
    public let differs: Bool

    public init(character: Character, differs: Bool) {
        self.character = character
        self.differs = differs
    }
}

/// Checks a Korean answer for a Recall question, typed or built from tiles (design §7.2, R6.4–R6.7).
public enum KoreanAnswerChecker {
    /// Unicode NFC, trim, remove all spaces, remove trailing `. ! ?`.
    public static func normalize(_ string: String) -> String {
        var text = string.precomposedStringWithCanonicalMapping.filter { !$0.isWhitespace }
        while let last = text.last, ".!?".contains(last) {
            text.removeLast()
        }
        return text
    }

    /// Matching, in this order:
    ///
    /// 1. normalize the input
    /// 2. it contains Latin letters → `.wrongScript`
    /// 3. it equals `korean` or any `acceptedKorean` (normalized the same way) → `.correct`
    /// 4. it equals the Korean form (or an accepted alternative) of another item in
    ///    `unlockedItems` whose meaning keys overlap with the target's → `.otherItem`
    /// 5. otherwise `.wrong(diff:)`, compared with `korean`
    ///
    /// There is no typo tolerance for Korean. `unlockedItems` may contain the target itself;
    /// it is skipped in step 4.
    public static func check(_ input: String, item: ContentItem, locale: String, unlockedItems: [ContentItem]) -> KoreanCheckResult {
        let answer = normalize(input)
        if Hangul.containsLatin(answer) { return .wrongScript }
        if acceptedForms(of: item).contains(answer) { return .correct }

        let isOtherItem = unlockedItems.contains { other in
            other.id != item.id
                && acceptedForms(of: other).contains(answer)
                && GermanNormalizer.meaningsOverlap(item, other, locale: locale)
        }
        if isOtherItem { return .otherItem(hint: item.recallPrompt(for: locale)) }

        return .wrong(diff: differingPositions(answer, normalize(item.korean)))
    }

    private static func acceptedForms(of item: ContentItem) -> Set<String> {
        Set(([item.korean] + (item.acceptedKorean ?? [])).map(normalize))
    }

    private static func differingPositions(_ answer: String, _ expected: String) -> [Int]? {
        let given = Hangul.syllables(answer)
        let wanted = Hangul.syllables(expected)
        guard given.count == wanted.count else { return nil }
        return given.indices.filter { given[$0] != wanted[$0] }
    }

    /// The characters of `korean` as written (spaces included), each marked when its syllable
    /// position is in `diff`. Spaces are never marked and do not count as positions.
    public static func markDifferences(in korean: String, diff: [Int]) -> [MarkedCharacter] {
        let differing = Set(diff)
        var position = 0
        return korean.map { character in
            guard !character.isWhitespace else {
                return MarkedCharacter(character: character, differs: false)
            }
            defer { position += 1 }
            return MarkedCharacter(character: character, differs: differing.contains(position))
        }
    }
}
