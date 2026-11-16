import Testing
import Foundation
@testable import KoreanCore

@Suite struct KoreanAnswerCheckerTests {
    private func check(_ input: String, _ korean: String, unlocked: [ContentItem]? = nil) throws -> KoreanCheckResult {
        let items = try levelOneItems()
        let target = try #require(items.first { $0.korean == korean })
        return KoreanAnswerChecker.check(input, item: target, locale: "de", unlockedItems: unlocked ?? items)
    }

    // MARK: normalize

    @Test(arguments: [
        ("물", "물"),
        ("  물  ", "물"),
        ("안녕 하세요", "안녕하세요"),
        ("물.", "물"),
        ("물!", "물"),
        ("물?", "물"),
        ("물 ?!.", "물"),
        ("물.물", "물.물"),
        ("", ""),
        ("...", ""),
    ])
    func normalize(_ input: String, _ expected: String) {
        #expect(KoreanAnswerChecker.normalize(input) == expected)
    }

    @Test func normalizeComposesDecomposedHangul() {
        #expect(KoreanAnswerChecker.normalize("\u{1106}\u{116E}\u{11AF}") == "물")
    }

    // MARK: checking

    @Test func exactKoreanFormIsCorrect() throws {
        #expect(try check("물", "물") == .correct)
        #expect(try check("안녕하세요", "안녕하세요") == .correct)
    }

    @Test func acceptedAlternativeIsCorrect() throws {
        #expect(try check("아뇨", "아니요") == .correct)
        #expect(try check("아니요", "아니요") == .correct)
    }

    @Test func spacesAndTrailingPunctuationAreIgnored() throws {
        #expect(try check(" 안녕 하세요 ", "안녕하세요") == .correct)
        #expect(try check("안녕하세요!", "안녕하세요") == .correct)
        #expect(try check("물.", "물") == .correct)
        #expect(try check("아 뇨?", "아니요") == .correct)
    }

    @Test func decomposedInputIsCorrect() throws {
        let decomposed = "물".decomposedStringWithCanonicalMapping
        #expect(decomposed.unicodeScalars.count == 3)
        #expect(try check(decomposed, "물") == .correct)
        #expect(try check("우유".decomposedStringWithCanonicalMapping, "우유") == .correct)
    }

    @Test(arguments: ["mul", "Wasser", "물a", "ㅁㅜㄹ x"])
    func latinLettersAreWrongScript(_ input: String) throws {
        #expect(try check(input, "물") == .wrongScript)
    }

    @Test func accentedLatinIsWrongScript() throws {
        #expect(try check("mül", "물") == .wrongScript)
    }

    @Test func wrongScriptComesBeforeEverythingElse() throws {
        #expect(try check("나x", "저") == .wrongScript)
    }

    @Test func otherItemWithSharedMeaning() throws {
        let formal = try levelOneItem("저")
        let informal = try levelOneItem("나")
        #expect(try check("나", "저") == .otherItem(hint: formal.recallPrompt(for: "de")))
        #expect(try check("저", "나") == .otherItem(hint: informal.recallPrompt(for: "de")))
    }

    @Test func otherItemHintIsTheTargetsRecallPrompt() {
        let target = TestSupport.word("w.a", "가", "ich (a)", recallHint: "ich, betont")
        let other = TestSupport.word("w.b", "나", "ich (b)")
        let result = KoreanAnswerChecker.check("나", item: target, locale: "de", unlockedItems: [target, other])
        #expect(result == .otherItem(hint: "ich, betont"))
    }

    @Test func otherItemHintFallsBackToPrimary() {
        let target = TestSupport.word("w.a", "가", "Haus")
        let other = TestSupport.word("w.b", "나", "Haus")
        let result = KoreanAnswerChecker.check("나", item: target, locale: "de", unlockedItems: [other])
        #expect(result == .otherItem(hint: "Haus"))
    }

    @Test func otherItemMatchesItsAcceptedKoreanForms() {
        let target = TestSupport.word("w.a", "가", "Haus")
        let other = TestSupport.word("w.b", "나", "Haus", acceptedKorean: ["다"])
        let result = KoreanAnswerChecker.check("다", item: target, locale: "de", unlockedItems: [target, other])
        #expect(result == .otherItem(hint: "Haus"))
    }

    @Test func lockedItemsAreNotOtherItems() throws {
        let items = try levelOneItems()
        let withoutNa = items.filter { $0.korean != "나" }
        let target = try #require(items.first { $0.korean == "저" })
        let result = KoreanAnswerChecker.check("나", item: target, locale: "de", unlockedItems: withoutNa)
        #expect(result == .wrong(diff: [0]))
    }

    @Test func itemWithoutSharedMeaningIsJustWrong() throws {
        #expect(try check("우유", "물") == .wrong(diff: nil))
    }

    @Test func targetItselfIsSkippedInOtherItemCheck() {
        let target = TestSupport.word("w.a", "가", "Haus")
        let result = KoreanAnswerChecker.check("나", item: target, locale: "de", unlockedItems: [target])
        #expect(result == .wrong(diff: [0]))
    }

    @Test func correctBeatsOtherItem() {
        let target = TestSupport.word("w.a", "가", "Haus")
        let twin = TestSupport.word("w.b", "가", "Haus")
        let result = KoreanAnswerChecker.check("가", item: target, locale: "de", unlockedItems: [twin])
        #expect(result == .correct)
    }

    // MARK: wrong and diff

    @Test func oneSyllableDifference() throws {
        #expect(try check("안녕하세오", "안녕하세요") == .wrong(diff: [4]))
        #expect(try check("감사합니가", "감사합니다") == .wrong(diff: [4]))
    }

    @Test func severalSyllableDifferences() throws {
        #expect(try check("간사함니다", "감사합니다") == .wrong(diff: [0, 2]))
    }

    @Test func differenceIgnoresSpacesInInputAndNormalizesTrailingPunctuation() throws {
        #expect(try check("안녕 하세오!", "안녕하세요") == .wrong(diff: [4]))
    }

    @Test func differentLengthHasNoDiff() throws {
        #expect(try check("안녕", "안녕하세요") == .wrong(diff: nil))
        #expect(try check("안녕하세요요", "안녕하세요") == .wrong(diff: nil))
    }

    @Test func emptyInputIsWrongWithoutDiff() throws {
        #expect(try check("", "물") == .wrong(diff: nil))
        #expect(try check("  ?", "물") == .wrong(diff: nil))
    }

    @Test func diffComparesAgainstKoreanNotAcceptedForms() throws {
        // 아뇨 is accepted, 아노 is not: it differs from 아니요 in length.
        #expect(try check("아노", "아니요") == .wrong(diff: nil))
        #expect(try check("아니오", "아니요") == .wrong(diff: [2]))
    }

    @Test func diffIsNeverEmptyForWrongAnswersOfEqualLength() throws {
        for (input, korean) in [("불", "물"), ("밥", "물"), ("둘", "셋")] {
            guard case .wrong(let diff?) = try check(input, korean) else {
                Issue.record("expected .wrong with a diff for \(input)")
                continue
            }
            #expect(!diff.isEmpty)
        }
    }

    // MARK: markDifferences

    @Test func marksOnlyDifferingSyllables() {
        let marked = KoreanAnswerChecker.markDifferences(in: "안녕하세요", diff: [1, 4])
        #expect(marked.map(\.character) == Array("안녕하세요"))
        #expect(marked.map(\.differs) == [false, true, false, false, true])
    }

    @Test func spacesAreNeverMarkedAndDoNotCountAsPositions() {
        let marked = KoreanAnswerChecker.markDifferences(in: "가 나 다", diff: [1])
        #expect(marked.map(\.character) == Array("가 나 다"))
        #expect(marked.map(\.differs) == [false, false, true, false, false])
    }

    @Test func emptyDiffMarksNothing() {
        let marked = KoreanAnswerChecker.markDifferences(in: "물", diff: [])
        #expect(marked == [MarkedCharacter(character: "물", differs: false)])
    }

    @Test func outOfRangePositionsAreIgnored() {
        let marked = KoreanAnswerChecker.markDifferences(in: "물", diff: [5])
        #expect(marked.map(\.differs) == [false])
    }

    @Test func markDifferencesOfEmptyWordIsEmpty() {
        #expect(KoreanAnswerChecker.markDifferences(in: "", diff: [0]).isEmpty)
    }
}


private func levelOneItems() throws -> [ContentItem] {
    let url = ContentLoader.bundledBaseURL.appendingPathComponent("levels/level-01.json")
    return try JSONDecoder().decode(Level.self, from: Data(contentsOf: url)).items
}

private func levelOneItem(_ korean: String) throws -> ContentItem {
    try #require(try levelOneItems().first { $0.korean == korean })
}
