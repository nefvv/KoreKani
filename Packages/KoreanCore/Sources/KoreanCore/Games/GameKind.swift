import Foundation

/// The vocabulary games (R31). They never change stages or statistics.
public enum GameKind: String, Sendable, CaseIterable, Identifiable {
    /// Guess a word letter by letter (jamo), like Wordle.
    case jamo
    /// Find hidden words in a grid of syllables ("Wortsalat").
    case wordSearch
    /// Put words into the right category.
    case sort
    /// Fill the gap in a sentence.
    case cloze

    public var id: String { rawValue }
}

/// Whether the games may be played now (R31.2): first the day's "dry" reviews, then play.
public enum GameGate: Sendable, Equatable {
    case open
    /// So many reviews are still to do today.
    case locked(remaining: Int)
    /// Too few learned words for any game; so many are missing.
    case tooFewWords(missing: Int)

    /// Reviews of the day that open the games.
    public static let dailyReviews = 10
    /// Learned words the games need at least.
    public static let minimumWords = 10

    /// Open after `dailyReviews` reviews today, or as soon as nothing is due any more.
    public static func evaluate(learnedWords: Int, reviewsToday: Int, dueCount: Int) -> GameGate {
        if learnedWords < minimumWords { return .tooFewWords(missing: minimumWords - learnedWords) }
        let remaining = min(dailyReviews - reviewsToday, dueCount)
        return remaining > 0 ? .locked(remaining: remaining) : .open
    }
}

/// What a game is built from: the learner's words in playing order and a generator.
public struct GameDeal: Sendable {
    /// Learned words (stage 1–9), the ones to prefer first. Each game takes the first that suit it.
    public let words: [ContentItem]
    public let locale: String
    public var rng: SeededGenerator

    public init(words: [ContentItem], locale: String, rng: SeededGenerator) {
        self.words = words
        self.locale = locale
        self.rng = rng
    }

    /// Learned words in random order. Difficult words (R26) have a double chance to stand in front. Due
    /// words come last: a game just before a word's review would make that review too easy (R31.4).
    public static func make(states: [ItemState], content: Content, now: Date, rng: SeededGenerator) -> GameDeal {
        var rng = rng
        let learned = states.filter { $0.stage > 0 }.compactMap { state -> (item: ContentItem, isDue: Bool, order: Double)? in
            guard let item = content.item(id: state.itemID) else { return nil }
            let draw = Double.random(in: 0..<1, using: &rng)
            let order = state.isDifficult ? min(draw, Double.random(in: 0..<1, using: &rng)) : draw
            return (item, state.isDue(at: now), order)
        }
        let sorted = learned.sorted { $0.isDue == $1.isDue ? $0.order < $1.order : !$0.isDue }
        return GameDeal(words: sorted.map(\.item), locale: content.locale, rng: rng)
    }
}
