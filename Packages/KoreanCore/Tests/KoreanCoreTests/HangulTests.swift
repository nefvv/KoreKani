import Testing
import Foundation
@testable import KoreanCore

@Suite struct HangulTests {
    @Test(arguments: [
        ("가", 0, 0, 0),
        ("한", 18, 0, 4),
        ("읽", 11, 20, 9),
        ("힣", 18, 20, 27),
    ])
    func decomposeIndices(_ syllable: String, _ initial: Int, _ medial: Int, _ final: Int) throws {
        let jamo = try #require(Hangul.decompose(Character(syllable)))
        #expect(jamo == Hangul.Jamo(initial: initial, medial: medial, final: final))
    }

    @Test func decomposeGa() throws {
        let jamo = try #require(Hangul.decompose("가"))
        #expect(jamo.initialCharacter == "ㄱ")
        #expect(jamo.medialCharacter == "ㅏ")
        #expect(jamo.finalCharacter == nil)
    }

    @Test func decomposeHan() throws {
        let jamo = try #require(Hangul.decompose("한"))
        #expect(jamo.initialCharacter == "ㅎ")
        #expect(jamo.medialCharacter == "ㅏ")
        #expect(jamo.finalCharacter == "ㄴ")
    }

    @Test func decomposeIlg() throws {
        let jamo = try #require(Hangul.decompose("읽"))
        #expect(jamo.initialCharacter == "ㅇ")
        #expect(jamo.medialCharacter == "ㅣ")
        #expect(jamo.finalCharacter == "ㄺ")
    }

    @Test(arguments: ["a", "ㄱ", "1", " ", "é"])
    func decomposeRejectsNonSyllables(_ text: String) {
        #expect(Hangul.decompose(Character(text)) == nil)
    }

    @Test func jamoTablesHaveUnicodeSizes() {
        #expect(Hangul.initials.count == 19)
        #expect(Hangul.medials.count == 21)
        #expect(Hangul.finals.count == 28)
    }

    @Test(arguments: [("가", true), ("힣", true), ("ㄱ", false), ("a", false), ("\u{ABFF}", false), ("\u{D7A4}", false)])
    func isHangulSyllable(_ text: String, _ expected: Bool) {
        #expect(Hangul.isHangulSyllable(Character(text)) == expected)
    }

    @Test func decomposedSyllableIsNotASyllable() {
        // ᄒ + ᅡ + ᆫ as separate scalars forms one Character, but not a precomposed syllable.
        let decomposed = Character("\u{1112}\u{1161}\u{11AB}")
        #expect(!Hangul.isHangulSyllable(decomposed))
    }

    @Test(arguments: [
        ("mul", true), ("Wasser", true), ("ä", true), ("ß", true), ("물 a", true),
        ("물", false), ("", false), ("123 ?!", false), ("×", false), ("÷", false),
    ])
    func containsLatin(_ text: String, _ expected: Bool) {
        #expect(Hangul.containsLatin(text) == expected)
    }

    @Test(arguments: [
        ("물", true), ("ㄱ", true), ("ㅏ", true), ("\u{1112}\u{1161}", true), ("hello 물", true),
        ("Wasser", false), ("", false), ("äöü", false),
    ])
    func containsHangul(_ text: String, _ expected: Bool) {
        #expect(Hangul.containsHangul(text) == expected)
    }

    @Test(arguments: [
        ("안녕하세요", true), ("아니 요", true), ("물", true),
        ("", false), ("mul", false), ("물1", false), ("ㄱ", false), ("물\n물", false),
        ("\u{1112}\u{1161}\u{11AB}", false),
    ])
    func isHangulSyllablesAndSpaces(_ text: String, _ expected: Bool) {
        #expect(Hangul.isHangulSyllablesAndSpaces(text) == expected)
    }

    @Test func syllablesOfWord() {
        #expect(Hangul.syllables("안녕하세요") == Array("안녕하세요"))
    }

    @Test func syllablesDropWhitespace() {
        #expect(Hangul.syllables(" 감사 합니다\n") == Array("감사합니다"))
    }

    @Test func syllablesComposeDecomposedInput() {
        #expect(Hangul.syllables("\u{1112}\u{1161}\u{11AB}") == ["한"])
    }

    @Test func syllablesOfEmptyString() {
        #expect(Hangul.syllables("").isEmpty)
    }
}
