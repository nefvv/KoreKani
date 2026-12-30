import Foundation
import Testing
@testable import KoreanCore

@Suite struct JamoPuzzleTests {
    private func item(_ korean: String) -> ContentItem {
        ContentItem(id: korean, korean: korean, wordClass: .noun, meanings: ["de": LocalizedMeaning(primary: korean, accepted: [korean])])
    }

    @Test(arguments: [("학교", "ㅎㅏㄱㄱㅛ"), ("의자", "ㅇㅡㅣㅈㅏ"), ("원", "ㅇㅜㅓㄴ"), ("닭", "ㄷㅏㄹㄱ"), ("빵", "ㅃㅏㅇ"),
                      ("있다", "ㅇㅣㅆㄷㅏ"), ("과일", "ㄱㅗㅏㅇㅣㄹ"), ("읽어", "ㅇㅣㄹㄱㅇㅓ"), ("달기", "ㄷㅏㄹㄱㅣ")])
    func splitsAndComposes(word: String, letters: String) {
        #expect(JamoPuzzle.letters(of: word) == Array(letters))
        #expect(JamoPuzzle.compose(Array(letters)) == word)
    }

    @Test func looseLettersStay() {
        #expect(JamoPuzzle.compose(Array("ㅏㅎㅎㅏㄸ")) == "ㅏㅎ하ㄸ")
        #expect(JamoPuzzle.letters(of: "학 교") == nil)
        #expect(JamoPuzzle.letters(of: "TV") == nil)
    }

    @Test func doubleLettersAreMarkedOnlyAsOftenAsTheyOccur() {
        let marks = { (guess: String, target: String) in JamoPuzzle.marks(Array(guess), against: Array(target)) }
        #expect(marks("ㄱㄱㄱㅏ", "ㄴㄱㅏㅏ") == [.absent, .correct, .absent, .correct])
        #expect(marks("ㅏㅏㄴㄴ", "ㄴㅏㄱㅁ") == [.absent, .correct, .present, .absent])
    }

    @Test func playAndBlossoms() throws {
        var puzzle = try #require(JamoPuzzle(item: item("학교")))
        #expect(puzzle.syllableCount == 2)
        #expect(puzzle.submit() == nil)
        for letter in "ㅎㅏㄱㄱㅛ" { puzzle.type(letter) }
        puzzle.submit()
        #expect(puzzle.isSolved && puzzle.isOver && puzzle.blossoms == 3)
        #expect(puzzle.knownLetters["ㄱ"] == .correct)

        var failed = try #require(JamoPuzzle(item: item("학교")))
        for _ in 1...6 {
            for letter in "ㅁㅁㅁㅁㅁ" { failed.type(letter) }
            failed.submit()
        }
        #expect(failed.isOver && !failed.isSolved && failed.blossoms == 1)

        var helped = try #require(JamoPuzzle(item: item("학교")))
        helped.useHint()
        for letter in "ㅎㅏㄱㄱㅛ" { helped.type(letter) }
        helped.submit()
        #expect(helped.blossoms == 2)
    }

    @Test func prefersAnotherWordThanThePlayedOne() {
        let deal = GameDeal(words: [item("물"), item("학교"), item("사람")], locale: "de", rng: SeededGenerator(seed: 1))
        #expect(JamoPuzzle.make(from: deal)?.item.korean == "학교")
        #expect(JamoPuzzle.make(from: deal, excluding: ["학교"])?.item.korean == "사람")
        #expect(JamoPuzzle.make(from: deal, excluding: ["학교", "사람"])?.item.korean == "학교")
    }

    @Test func everyShippedWordOfSuitableLengthRoundTrips() throws {
        let words = try ContentLoader.loadBundled(preferredLanguages: ["de"]).allItems.compactMap { JamoPuzzle(item: $0) }
        #expect(words.count > 200)
        // A keyboard would compose the same syllables again.
        #expect(words.allSatisfy { JamoPuzzle.compose($0.target) == $0.item.korean })
    }

    @Test(arguments: [Int?.some(1), 2, 3, nil])
    func bundledDealsAreSolvable(levels: Int?) throws {
        let content = try ContentLoader.loadBundled(preferredLanguages: ["de"])
        let items = levels.map { count in content.levels.prefix(count).flatMap(\.items) } ?? content.allItems
        for seed in UInt64(1)...(levels == nil ? 200 : 70) {
            var rng = SeededGenerator(seed: seed)
            let deal = GameDeal(words: items.shuffled(using: &rng), locale: "de", rng: rng)
            var puzzle = try #require(JamoPuzzle.make(from: deal), "seed \(seed)")
            #expect(JamoPuzzle.letterCount.contains(puzzle.target.count))
            puzzle.target.forEach { puzzle.type($0) }
            puzzle.submit()
            #expect(puzzle.isSolved)
        }
    }
}
