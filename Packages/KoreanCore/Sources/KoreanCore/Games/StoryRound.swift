import Foundation

/// A little story of the game "Lückentext" (R31.9): `content/stories.json`, built from
/// `scripts/content/stories.txt`.
public struct Story: Sendable, Equatable, Identifiable, Decodable {
    /// A part of a line. With an `item` it is a word of the list that may become a gap.
    public struct Piece: Sendable, Equatable, Decodable {
        public let text: String
        public let item: String?

        public init(_ text: String, item: String? = nil) {
            self.text = text
            self.item = item
        }
    }

    public struct Line: Sendable, Equatable, Decodable {
        public let ko: [Piece]
        public let translation: [String: String]

        public init(ko: [Piece], translation: [String: String]) {
            self.ko = ko
            self.translation = translation
        }
    }

    public let id: String
    public let title: [String: String]
    public let lines: [Line]

    public init(id: String, title: [String: String], lines: [Line]) {
        self.id = id
        self.title = title
        self.lines = lines
    }

    public static func loadAll(baseURL: URL = ContentLoader.bundledBaseURL) throws -> [Story] {
        struct File: Decodable { let stories: [Story] }
        let data = try Data(contentsOf: baseURL.appendingPathComponent("stories.json"))
        return try JSONDecoder().decode(File.self, from: data).stories
    }
}

/// One game of "Lückentext" with a story (R31.9): several gaps, one bank of words. The learner fills the
/// gaps in any order, may change them, and checks the whole story once.
public struct StoryRound: Sendable, Equatable {
    public struct Gap: Sendable, Equatable {
        public let item: ContentItem
        /// The word as it stands in the story (마셨어요).
        public let answer: String
        public fileprivate(set) var placed: String?

        public var isRight: Bool { placed == answer }
    }

    public enum Part: Sendable, Equatable {
        case text(String)
        /// Index into `gaps`.
        case gap(Int)
    }

    public struct Line: Sendable, Equatable {
        /// What stands between two spaces, kept together when the line wraps: a gap and its particle.
        public let tokens: [[Part]]
        /// The complete Korean line.
        public let sentence: String
        public let translation: String
    }

    public static let gapCount = 6
    public static let minimumGaps = 4
    /// Words in the bank that belong into no gap.
    public static let distractorCount = 2

    public let storyID: String
    public let title: String
    public let lines: [Line]
    public private(set) var gaps: [Gap]
    /// The words to choose from, all different.
    public let bank: [String]
    /// The gap the next word goes into; nil when all are full or after the check.
    public private(set) var selected: Int? = 0
    public private(set) var isChecked = false

    public var isFull: Bool { gaps.allSatisfy { $0.placed != nil } }
    public var progress: Double { Double(gaps.count { $0.placed != nil }) / Double(max(1, gaps.count)) }
    public var correctCount: Int { gaps.count(where: \.isRight) }
    public var blossoms: Int { SortRound.blossoms(correct: correctCount, total: gaps.count) }

    public func isUsed(_ word: String) -> Bool { gaps.contains { $0.placed == word } }

    /// Chooses the gap to fill next. A filled one gives its word back to the bank.
    public mutating func select(_ gap: Int) {
        guard !isChecked, gaps.indices.contains(gap) else { return }
        gaps[gap].placed = nil
        selected = gap
    }

    /// Puts a word of the bank into the selected gap and goes on to the next empty one.
    public mutating func place(_ word: String) {
        guard !isChecked, let selected, bank.contains(word), !isUsed(word) else { return }
        gaps[selected].placed = word
        let order = Array(gaps.indices[(selected + 1)...]) + Array(gaps.indices[..<selected])
        self.selected = order.first { gaps[$0].placed == nil }
    }

    /// Shows what is right. Returns false when a gap is still empty or the story is already checked.
    @discardableResult
    public mutating func check() -> Bool {
        guard isFull, !isChecked else { return false }
        isChecked = true
        selected = nil
        return true
    }

    /// A story with at least `minimumGaps` learned words: one never played, else the one played longest ago.
    /// `played`: story ids, the latest last. nil when no story fits the learner's words yet.
    public static func make(
        deal: GameDeal, stories: [Story], categories: WordCategories, played: [String]
    ) -> StoryRound? {
        var rng = deal.rng
        let rank = Dictionary(deal.words.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
        let fitting = stories.shuffled(using: &rng).filter { story in
            story.lines.flatMap(\.ko).count { $0.item.map { rank[$0] != nil } ?? false } >= minimumGaps
        }
        func lastPlayed(_ story: Story) -> Int { played.lastIndex(of: story.id) ?? -1 }
        guard let story = fitting.min(by: { lastPlayed($0) < lastPlayed($1) }) else { return nil }

        // The learner's words in playing order (difficult ones first, due ones last) become the gaps.
        let chosen = Set(
            story.lines.flatMap(\.ko).compactMap(\.item).filter { rank[$0] != nil }
                .sorted { rank[$0, default: 0] < rank[$1, default: 0] }.prefix(gapCount)
        )
        var gaps: [Gap] = []
        var lines: [Line] = []
        for line in story.lines {
            var tokens: [[Part]] = [[]]
            for piece in line.ko {
                if let id = piece.item, chosen.contains(id), let index = rank[id] {
                    tokens[tokens.count - 1].append(.gap(gaps.count))
                    gaps.append(Gap(item: deal.words[index], answer: piece.text))
                    continue
                }
                for (number, word) in piece.text.split(separator: " ", omittingEmptySubsequences: false).enumerated() {
                    if number > 0 { tokens.append([]) }
                    if !word.isEmpty { tokens[tokens.count - 1].append(.text(String(word))) }
                }
            }
            lines.append(Line(
                tokens: tokens.filter { !$0.isEmpty }, sentence: line.ko.map(\.text).joined(),
                translation: text(line.translation, locale: deal.locale)
            ))
        }

        // Extra words that cannot be meant: nouns of a topic no gap has, and not part of the story.
        let whole = lines.map(\.sentence).joined(separator: "\n")
        var topics = Set(gaps.compactMap { categories.categoryOfItem[$0.item.id] })
        var extras: [String] = []
        for word in deal.words where extras.count < distractorCount {
            guard let topic = categories.categoryOfItem[word.id], !whole.contains(word.korean),
                  topics.insert(topic).inserted
            else { continue }
            extras.append(word.korean)
        }
        return StoryRound(
            storyID: story.id, title: text(story.title, locale: deal.locale), lines: lines, gaps: gaps,
            bank: (gaps.map(\.answer) + extras).shuffled(using: &rng)
        )
    }

    private static func text(_ texts: [String: String], locale: String) -> String {
        texts[locale] ?? texts.sorted { $0.key < $1.key }.first?.value ?? ""
    }
}
