import Foundation

/// "Wortsalat" (R31.6): words hidden to the right or downwards in a grid of syllables; the German
/// meanings are the clues.
public struct WordSearchPuzzle: Sendable, Equatable {
    public struct Cell: Sendable, Hashable {
        public let row: Int
        public let column: Int

        public init(row: Int, column: Int) {
            self.row = row
            self.column = column
        }
    }

    public struct Entry: Sendable, Equatable {
        public let item: ContentItem
        /// From the first to the last syllable.
        public let cells: [Cell]
        public let clue: String
    }

    public static let wordCount = 5...6
    public static let syllableCount = 2...4
    public static let sizes = [6, 7]

    public let size: Int
    public let grid: [[Character]]
    public let entries: [Entry]
    /// Indices into `entries`, in the order they were found.
    public private(set) var found: [Int] = []
    /// Indices of the entries whose first syllable a hint has marked.
    public private(set) var hinted: [Int] = []
    public private(set) var isRevealed = false

    public var isComplete: Bool { isRevealed || found.count == entries.count }
    /// 0 when the solution was shown before any word was found: that is not a finished game (R31.5).
    public var blossoms: Int {
        if isRevealed { return found.isEmpty ? 0 : 1 }
        return hinted.count > 1 ? 1 : hinted.isEmpty ? 3 : 2
    }

    public subscript(cell: Cell) -> Character { grid[cell.row][cell.column] }

    /// The entry that runs between the two cells, in either direction; found or not.
    public func entry(between first: Cell, and last: Cell) -> Int? {
        entries.indices.first { index in
            let cells = entries[index].cells
            return (cells.first == first && cells.last == last) || (cells.first == last && cells.last == first)
        }
    }

    /// Marks and returns the entry between the two cells; nil when there is none or it is already found.
    @discardableResult
    public mutating func select(_ first: Cell, _ last: Cell) -> Int? {
        guard !isComplete, let index = entry(between: first, and: last), !found.contains(index) else { return nil }
        found.append(index)
        return index
    }

    /// Marks the start of the next word that is neither found nor hinted.
    public mutating func hint() {
        guard !isComplete, let index = entries.indices.first(where: { !found.contains($0) && !hinted.contains($0) })
        else { return }
        hinted.append(index)
    }

    public mutating func reveal() {
        guard !isComplete else { return }
        isRevealed = true
    }

    // MARK: - Building

    /// Nil when the deal has fewer than five suitable words. `played` are left out if enough others remain.
    public static func make(from deal: inout GameDeal, excluding played: Set<String> = []) -> WordSearchPuzzle? {
        let suitable = deal.words.filter { item in
            let syllables = Array(item.korean)
            return syllableCount.contains(syllables.count) && syllables.allSatisfy(Hangul.isHangulSyllable)
        }
        let ordered = suitable.filter { !played.contains($0.id) } + suitable.filter { played.contains($0.id) }
        for count in wordCount.reversed() {
            let words = pick(count, from: ordered, locale: deal.locale)
            guard words.count == count else { continue }
            for size in sizes {
                for _ in 0..<60 {
                    if let puzzle = build(words, size: size, deal: &deal) { return puzzle }
                }
            }
        }
        return nil
    }

    /// The first words that differ in clue and do not contain one another.
    private static func pick(_ count: Int, from items: [ContentItem], locale: String) -> [ContentItem] {
        var picked: [ContentItem] = []
        for item in items where picked.count < count {
            let clashes = picked.contains { other in
                other.korean.contains(item.korean) || item.korean.contains(other.korean)
                    || other.meaning(for: locale).primary == item.meaning(for: locale).primary
            }
            if !clashes { picked.append(item) }
        }
        return picked
    }

    private static func build(_ words: [ContentItem], size: Int, deal: inout GameDeal) -> WordSearchPuzzle? {
        var cells: [[Character?]] = Array(repeating: Array(repeating: nil, count: size), count: size)
        var entries: [Entry] = []
        // Long words first: they have the fewest places.
        for item in words.sorted(by: { $0.korean.count > $1.korean.count }) {
            let syllables = Array(item.korean)
            var places: [[Cell]] = []
            for row in 0..<size {
                for column in 0..<size {
                    for (down, right) in [(0, 1), (1, 0)] {
                        let path = syllables.indices.map { Cell(row: row + $0 * down, column: column + $0 * right) }
                        guard let end = path.last, end.row < size, end.column < size else { continue }
                        let fits = zip(path, syllables).allSatisfy { cell, syllable in
                            cells[cell.row][cell.column].map { $0 == syllable } ?? true
                        }
                        // A word lying completely on others could not be told apart.
                        let isNew = path.contains { cells[$0.row][$0.column] == nil }
                        if fits && isNew { places.append(path) }
                    }
                }
            }
            guard let path = places.randomElement(using: &deal.rng) else { return nil }
            for (cell, syllable) in zip(path, syllables) { cells[cell.row][cell.column] = syllable }
            entries.append(Entry(item: item, cells: path, clue: item.meaning(for: deal.locale).primary))
        }

        let targets = words.map(\.korean)
        let chosen = Set(targets)
        var syllables = deal.words.filter { !chosen.contains($0.korean) }
            .flatMap { Array($0.korean).filter(Hangul.isHangulSyllable) }
        if syllables.isEmpty { syllables = targets.flatMap { Array($0) } }
        // Filling should not make up any other word the learner knows, nor a second copy of a target.
        let known = Set(deal.words.map(\.korean).filter { $0.count > 1 })
        for row in 0..<size {
            for column in 0..<size where cells[row][column] == nil {
                for _ in 0..<30 {
                    cells[row][column] = syllables.randomElement(using: &deal.rng)
                    if !formsWord(known, in: cells, through: Cell(row: row, column: column)) { break }
                }
            }
        }
        let grid = cells.map { $0.map { $0 ?? " " } }
        guard targets.allSatisfy({ occurrences(of: $0, in: grid) == 1 }) else { return nil }
        // Clues in random order, so their order says nothing about length or place.
        return WordSearchPuzzle(size: size, grid: grid, entries: entries.shuffled(using: &deal.rng))
    }

    private static func formsWord(_ words: Set<String>, in cells: [[Character?]], through cell: Cell) -> Bool {
        let size = cells.count
        let lines = [cells[cell.row], (0..<size).map { cells[$0][cell.column] }]
        for (line, position) in zip(lines, [cell.column, cell.row]) {
            for start in 0...position {
                var text = ""
                for index in start..<size {
                    guard let syllable = line[index] else { break }
                    text.append(syllable)
                    if index >= position, words.contains(text) { return true }
                }
            }
        }
        return false
    }

    /// How often the word can be read to the right or downwards.
    static func occurrences(of word: String, in grid: [[Character]]) -> Int {
        let rows = grid.map { String($0) }
        let columns = grid.indices.map { column in String(grid.map { $0[column] }) }
        return (rows + columns).reduce(0) { total, line in
            let characters = Array(line)
            let length = word.count
            guard characters.count >= length else { return total }
            return total + (0...(characters.count - length)).filter { String(characters[$0..<$0 + length]) == word }.count
        }
    }
}
