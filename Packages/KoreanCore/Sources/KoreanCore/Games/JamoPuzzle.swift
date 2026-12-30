import Foundation

/// The letter guessing game (R31.6): a word as typed on the 2-beolsik keyboard (학교 = ㅎㅏㄱㄱㅛ),
/// 6 tries, every letter marked like in Wordle.
public struct JamoPuzzle: Sendable, Equatable {
    public enum Mark: Int, Sendable, Comparable {
        case absent, present, correct

        public static func < (lhs: Mark, rhs: Mark) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    public struct Guess: Sendable, Equatable {
        public let letters: [Character]
        public let marks: [Mark]
    }

    public static let maxTries = 6
    public static let letterCount = 4...6

    public let item: ContentItem
    /// The word to find, as keyboard letters.
    public let target: [Character]
    public private(set) var guesses: [Guess] = []
    /// The row being typed.
    public private(set) var typed: [Character] = []
    public private(set) var usedHint = false

    /// Nil when the item is not a word of Hangul syllables with 4 to 6 letters.
    public init?(item: ContentItem) {
        guard let target = Self.letters(of: item.korean), Self.letterCount.contains(target.count) else { return nil }
        self.item = item
        self.target = target
    }

    /// The first word of the deal that suits and was not just played; a played one if there is no other.
    public static func make(from deal: GameDeal, excluding played: Set<String> = []) -> JamoPuzzle? {
        let suitable = deal.words.lazy.compactMap { JamoPuzzle(item: $0) }
        return suitable.first { !played.contains($0.item.id) } ?? suitable.first
    }

    public var syllableCount: Int { item.korean.count }
    public var isSolved: Bool { guesses.last?.letters == target }
    public var isOver: Bool { isSolved || guesses.count >= Self.maxTries }
    public var isRowFull: Bool { typed.count == target.count }

    public mutating func type(_ letter: Character) {
        guard !isOver, !isRowFull else { return }
        typed.append(letter)
    }

    public mutating func delete() {
        guard !isOver, !typed.isEmpty else { return }
        typed.removeLast()
    }

    /// Judges a full row. Any letters are accepted: there is no dictionary check.
    @discardableResult
    public mutating func submit() -> Guess? {
        guard !isOver, isRowFull else { return nil }
        let guess = Guess(letters: typed, marks: Self.marks(typed, against: target))
        guesses.append(guess)
        typed = []
        return guess
    }

    public mutating func useHint() { usedHint = true }

    /// What is known about each guessed letter: its best mark so far.
    public var knownLetters: [Character: Mark] {
        var known: [Character: Mark] = [:]
        for guess in guesses {
            for (letter, mark) in zip(guess.letters, guess.marks) {
                known[letter] = max(known[letter] ?? .absent, mark)
            }
        }
        return known
    }

    /// 3 for up to 3 tries, 2 for up to 5, else 1; with the hint at most 2.
    public var blossoms: Int {
        let earned = !isSolved ? 1 : guesses.count <= 3 ? 3 : guesses.count <= 5 ? 2 : 1
        return usedHint ? min(earned, 2) : earned
    }

    /// Right places first; then each remaining letter of the target can be "elsewhere" only once.
    public static func marks(_ letters: [Character], against target: [Character]) -> [Mark] {
        var marks = [Mark](repeating: .absent, count: letters.count)
        var open: [Character: Int] = [:]
        for (index, letter) in target.enumerated() {
            if index < letters.count, letters[index] == letter {
                marks[index] = .correct
            } else {
                open[letter, default: 0] += 1
            }
        }
        for (index, letter) in letters.enumerated() where marks[index] != .correct {
            if let count = open[letter], count > 0 {
                marks[index] = .present
                open[letter] = count - 1
            }
        }
        return marks
    }

    // MARK: - Letters

    /// Vowels and final consonants that are typed with two keys.
    private static let split: [Character: [Character]] = [
        "ㅘ": ["ㅗ", "ㅏ"], "ㅙ": ["ㅗ", "ㅐ"], "ㅚ": ["ㅗ", "ㅣ"], "ㅝ": ["ㅜ", "ㅓ"], "ㅞ": ["ㅜ", "ㅔ"],
        "ㅟ": ["ㅜ", "ㅣ"], "ㅢ": ["ㅡ", "ㅣ"],
        "ㄳ": ["ㄱ", "ㅅ"], "ㄵ": ["ㄴ", "ㅈ"], "ㄶ": ["ㄴ", "ㅎ"], "ㄺ": ["ㄹ", "ㄱ"], "ㄻ": ["ㄹ", "ㅁ"],
        "ㄼ": ["ㄹ", "ㅂ"], "ㄽ": ["ㄹ", "ㅅ"], "ㄾ": ["ㄹ", "ㅌ"], "ㄿ": ["ㄹ", "ㅍ"], "ㅀ": ["ㄹ", "ㅎ"],
        "ㅄ": ["ㅂ", "ㅅ"],
    ]

    /// The keys that type the word; nil unless it consists of Hangul syllables only.
    public static func letters(of word: String) -> [Character]? {
        var letters: [Character] = []
        for character in word.precomposedStringWithCanonicalMapping {
            guard let jamo = Hangul.decompose(character) else { return nil }
            for part in [jamo.initialCharacter, jamo.medialCharacter, jamo.finalCharacter].compactMap({ $0 }) {
                letters += split[part] ?? [part]
            }
        }
        return letters.isEmpty ? nil : letters
    }

    /// What a Korean keyboard would show for these keys; letters that form no syllable stay as they are.
    public static func compose(_ letters: [Character]) -> String {
        func at(_ index: Int) -> Character? { index < letters.count ? letters[index] : nil }
        func joined(_ first: Character?, _ second: Character?) -> Character? {
            guard let first, let second else { return nil }
            return split.first { $0.value == [first, second] }?.key
        }
        func isVowel(_ letter: Character?) -> Bool { letter.map(Hangul.medials.contains) ?? false }
        /// A consonant that can end a syllable and does not start the next one.
        func isFree(_ index: Int) -> Bool {
            guard let letter = at(index), Hangul.finals.dropFirst().contains(letter) else { return false }
            return !isVowel(at(index + 1))
        }

        var result = ""
        var index = 0
        while index < letters.count {
            guard let initial = Hangul.initials.firstIndex(of: letters[index]), let vowel = at(index + 1), isVowel(vowel) else {
                result.append(letters[index])
                index += 1
                continue
            }
            index += 2
            var medial = vowel
            if let compound = joined(vowel, at(index)), isVowel(compound) {
                medial = compound
                index += 1
            }
            var final = 0
            if let compound = joined(at(index), at(index + 1)), !isVowel(compound), isFree(index + 1) {
                final = Hangul.finals.firstIndex(of: compound) ?? 0
                index += 2
            } else if isFree(index), let letter = at(index) {
                final = Hangul.finals.firstIndex(of: letter) ?? 0
                index += 1
            }
            let value = 0xAC00 + initial * 588 + (Hangul.medials.firstIndex(of: medial) ?? 0) * 28 + final
            if let scalar = Unicode.Scalar(value) { result.unicodeScalars.append(scalar) }
        }
        return result
    }
}
