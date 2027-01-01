import Foundation
import Testing
@testable import KoreanCore

@Suite struct GermanNumbersTests {
    private func check(_ input: String, _ primary: String, accepted: [String]? = nil) -> GermanCheckResult {
        GermanAnswerChecker.check(
            input, item: TestSupport.word("w.x", "가", primary, accepted: accepted ?? [primary]), locale: "de"
        )
    }

    @Test func numbersAreWrittenOut() {
        let expected = [
            0: "null", 1: "eins", 6: "sechs", 12: "zwölf", 16: "sechzehn", 17: "siebzehn", 21: "einundzwanzig", 30: "dreißig",
            99: "neunundneunzig", 100: "hundert", 101: "hunderteins", 250: "zweihundertfünfzig", 1000: "tausend",
            2027: "zweitausendsiebenundzwanzig", 10000: "zehntausend", 21000: "einundzwanzigtausend",
            101_000: "hunderteintausend", 1_000_000: "eine Million", 100_000_000: "hundert Millionen",
        ]
        for (number, word) in expected { #expect(GermanNumbers.cardinal(number) == word) }
        #expect(GermanNumbers.cardinal(1_000_001) == nil)
    }

    @Test func digitsCountLikeTheWord() {
        #expect(check("6", "sechs") == .correct)
        #expect(check(" 6 ", "sechs") == .correct)
        #expect(check("1", "eins") == .correct)
        #expect(check("1", "ein (Zählform)") == .correct)
        #expect(check("20", "zwanzig (vor Zähleinheit)") == .correct)
        #expect(check("10000", "zehntausend") == .correct)
        #expect(check("10.000", "zehntausend") == .correct)
        #expect(check("10 000", "zehntausend") == .correct)
        #expect(check("3 Tage", "drei Tage") == .correct)
        #expect(check("1 Tag", "ein Tag") == .correct)
        #expect(check("3 oder 4", "drei oder vier") == .correct)
        #expect(check("100000000", "hundert Millionen") == .correct)
        #expect(check("100 Millionen", "hundert Millionen") == .correct)
    }

    @Test func aDotMakesAnOrdinal() {
        #expect(check("1.", "erste(r)") == .correct)
        #expect(check("2.", "zweite(r)") == .correct)
        #expect(check("1. Tag", "erster Tag") == .correct)
        #expect(check("1. Mal", "erstes Mal") == .correct)
        #expect(check("1", "erste(r)") == .wrong)
    }

    @Test func otherNumbersStayWrong() {
        #expect(check("7", "sechs") == .wrong)
        #expect(check("60", "sechs") == .wrong)
        #expect(check("6x", "sechs") == .wrong)
        #expect(check("2 Tage", "drei Tage") == .wrong)
        #expect(check("10 Millionen", "hundert Millionen", accepted: ["hundert Millionen", "100 Millionen"]) == .wrong)
    }

    /// Two letters are a typo in "Flugzeug", but not between two numbers.
    @Test func aTypoNeverChangesTheNumber() {
        #expect(check("drei Tage", "zwei Tage") == .wrong)
        #expect(check("zwei Tgae", "zwei Tage") == .correctWithTypo(matched: "zwei Tage"))
        #expect(check("zwie Tage", "zwei Tage") == .correctWithTypo(matched: "zwei Tage"))
    }

    /// Every number word of the list can be answered with digits.
    @Test func everyNumberOfTheWordListTakesDigits() throws {
        let content = try TestSupport.bundledContent()
        var itemsByKey: [String: [ContentItem]] = [:]
        for item in content.allItems {
            for key in GermanNormalizer.meaningKeys(item, locale: "de") { itemsByKey[key, default: []].append(item) }
        }
        var found = 0
        for number in Array(1...100) + [1000, 10000] {
            guard let word = GermanNumbers.cardinal(number) else { continue }
            let key = GermanNormalizer.normalize(word)
            for item in itemsByKey[key] ?? [] {
                #expect(GermanAnswerChecker.check("\(number)", item: item, locale: "de") == .correct, "\(item.korean) \(number)")
                found += 1
            }
        }
        #expect(found >= 40)
    }
}
