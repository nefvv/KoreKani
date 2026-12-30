import Foundation
import Testing
@testable import KoreanCore

@Suite struct WordSearchPuzzleTests {
    private func deal(levels: Int?, seed: UInt64, content: Content) -> GameDeal {
        var rng = SeededGenerator(seed: seed)
        let items = levels.map { count in content.levels.prefix(count).flatMap(\.items) } ?? content.allItems
        return GameDeal(words: items.shuffled(using: &rng), locale: content.locale, rng: rng)
    }

    @Test(arguments: [Int?.some(1), 2, 3, nil])
    func bundledDealsAreSolvable(levels: Int?) throws {
        let content = try ContentLoader.loadBundled(preferredLanguages: ["de"])
        for seed in UInt64(1)...(levels == nil ? 200 : 70) {
            var deal = deal(levels: levels, seed: seed, content: content)
            var puzzle = try #require(WordSearchPuzzle.make(from: &deal), "seed \(seed)")
            #expect(WordSearchPuzzle.wordCount.contains(puzzle.entries.count))
            #expect(WordSearchPuzzle.sizes.contains(puzzle.size))
            #expect(Set(puzzle.entries.map(\.clue)).count == puzzle.entries.count)
            for entry in puzzle.entries {
                let word = entry.item.korean
                #expect(WordSearchPuzzle.syllableCount.contains(word.count))
                #expect(String(entry.cells.map { puzzle[$0] }) == word)
                #expect(WordSearchPuzzle.occurrences(of: word, in: puzzle.grid) == 1, "seed \(seed): \(word)")
                #expect(puzzle.entries.filter { $0.item.korean.contains(word) }.count == 1)
            }
            for entry in puzzle.entries {
                #expect(puzzle.select(entry.cells[0], entry.cells[entry.cells.count - 1]) != nil)
            }
            #expect(puzzle.isComplete && puzzle.blossoms == 3)
        }
    }

    @Test func hintsAndRevealCostBlossoms() throws {
        let content = try ContentLoader.loadBundled(preferredLanguages: ["de"])
        var deal = deal(levels: 3, seed: 4, content: content)
        var puzzle = try #require(WordSearchPuzzle.make(from: &deal))
        #expect(puzzle.select(WordSearchPuzzle.Cell(row: 0, column: 0), WordSearchPuzzle.Cell(row: 0, column: 0)) == nil)
        puzzle.hint()
        #expect(puzzle.blossoms == 2 && puzzle.hinted == [0])
        puzzle.hint()
        #expect(puzzle.blossoms == 1 && puzzle.hinted == [0, 1])
        var given = puzzle
        given.reveal()
        #expect(given.isComplete && given.blossoms == 0, "nothing found, nothing earned")
        let cells = puzzle.entries[0].cells
        #expect(puzzle.select(cells[0], cells[cells.count - 1]) == 0)
        puzzle.reveal()
        #expect(puzzle.isComplete && puzzle.blossoms == 1)
    }

    @Test func tooFewWordsGiveNoPuzzle() throws {
        let content = try ContentLoader.loadBundled(preferredLanguages: ["de"])
        var deal = GameDeal(words: Array(content.allItems.prefix(3)), locale: "de", rng: SeededGenerator(seed: 1))
        #expect(WordSearchPuzzle.make(from: &deal) == nil)
    }
}
