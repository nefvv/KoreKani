import Foundation

/// One game of "Sortieren" (R31.7): words put one after another into one of 2–3 topics.
public struct SortRound: Sendable, Equatable {
    public struct Entry: Sendable, Equatable {
        public let item: ContentItem
        public let category: WordCategory
    }

    public static let wordCount = 10
    public static let minimumWords = 6
    /// A topic takes part only with this many of the learner's words.
    public static let minimumPerCategory = 3

    public let categories: [WordCategory]
    public let entries: [Entry]
    public private(set) var index = 0
    /// The topic chosen for the current word; nil until answered.
    public private(set) var chosen: WordCategory?
    public private(set) var correctCount = 0

    public var current: Entry? { index < entries.count ? entries[index] : nil }
    public var isFinished: Bool { index >= entries.count }
    public var progress: Double { entries.isEmpty ? 0 : Double(index) / Double(entries.count) }
    public var blossoms: Int { Self.blossoms(correct: correctCount, total: entries.count) }

    /// 90 % right: 3, 60 %: 2, else 1.
    public static func blossoms(correct: Int, total: Int) -> Int {
        if correct * 10 >= total * 9 { return 3 }
        return correct * 10 >= total * 6 ? 2 : 1
    }

    /// Answers the current word. Returns whether it was right; a second answer is ignored (nil).
    @discardableResult
    public mutating func choose(_ category: WordCategory) -> Bool? {
        guard chosen == nil, let current else { return nil }
        chosen = category
        let isRight = category == current.category
        if isRight { correctCount += 1 }
        return isRight
    }

    /// The next word, once the current one is answered.
    public mutating func advance() {
        guard chosen != nil else { return }
        chosen = nil
        index += 1
    }

    /// nil when the learner's words do not fill two topics.
    public static func make(deal: GameDeal, categories: WordCategories) -> SortRound? {
        var rng = deal.rng
        var words: [WordCategory: [ContentItem]] = [:]
        for item in deal.words {
            if let category = categories.categoryOfItem[item.id] { words[category, default: []].append(item) }
        }
        let eligible = WordCategory.allCases
            .filter { words[$0, default: []].count >= minimumPerCategory }
            .shuffled(using: &rng)
        guard eligible.count >= 2 else { return nil }

        // The largest round these topics allow, none with more than half + 1.
        func size(_ topics: [WordCategory]) -> Int {
            stride(from: wordCount, through: 1, by: -1).first { n in
                topics.reduce(0) { $0 + min(words[$1, default: []].count, n / 2 + 1) } >= n
            } ?? 0
        }
        let count = min(eligible.count, Int.random(in: 2...3, using: &rng))
        var topics = Array(eligible.prefix(count))
        if size(topics) < wordCount {
            let largest = Array(eligible.enumerated()
                .sorted { (words[$0.element]!.count, $1.offset) > (words[$1.element]!.count, $0.offset) }
                .prefix(3).map(\.element))
            if size(largest) > size(topics) { topics = largest }
        }
        let total = size(topics)
        guard total >= minimumWords else { return nil }

        // Every topic gets its three, the rest goes by the deal's order.
        var taken: [WordCategory: Int] = [:]
        var picked: [Entry] = []
        for topic in topics {
            picked += words[topic, default: []].prefix(minimumPerCategory).map { Entry(item: $0, category: topic) }
            taken[topic] = minimumPerCategory
        }
        for item in deal.words where picked.count < total {
            guard let topic = categories.categoryOfItem[item.id], topics.contains(topic),
                  taken[topic, default: 0] < total / 2 + 1,
                  !picked.contains(where: { $0.item.id == item.id })
            else { continue }
            picked.append(Entry(item: item, category: topic))
            taken[topic, default: 0] += 1
        }
        return SortRound(categories: topics, entries: picked.shuffled(using: &rng))
    }
}
