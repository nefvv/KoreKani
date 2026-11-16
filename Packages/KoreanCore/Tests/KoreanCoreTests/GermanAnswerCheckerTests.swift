import Testing
import Foundation
@testable import KoreanCore

@Suite struct GermanAnswerCheckerTests {
    private func check(_ input: String, _ korean: String, synonyms: [String] = []) throws -> GermanCheckResult {
        GermanAnswerChecker.check(input, item: try levelOneItem(korean), locale: "de", userSynonyms: synonyms)
    }

    @Test(arguments: [(0, 0), (1, 0), (3, 0), (4, 1), (6, 1), (7, 2), (20, 2)])
    func toleranceBands(_ length: Int, _ expected: Int) {
        #expect(GermanAnswerChecker.tolerance(forLength: length) == expected)
    }

    // MARK: exact matches

    @Test(arguments: ["Milch", "milch", "MILCH", "  Milch  ", "die Milch", "Milch!", "Milch."])
    func exactMatchesForMilk(_ input: String) throws {
        #expect(try check(input, "우유") == .correct)
    }

    @Test(arguments: ["Danke schoen", "Danke schön", "danke schön!", "Dankeschön", "Vielen Dank", "danke", "Danke  schoen"])
    func exactMatchesForThanks(_ input: String) throws {
        #expect(try check(input, "감사합니다") == .correct)
    }

    @Test func decomposedUmlautMatches() throws {
        #expect(try check("Danke scho\u{0308}n", "감사합니다") == .correct)
    }

    @Test func eszettSpellingMatchesSs() {
        let item = TestSupport.word("w.a", "가", "Straße")
        #expect(GermanAnswerChecker.check("Strasse", item: item, locale: "de") == .correct)
        #expect(GermanAnswerChecker.check("Straße", item: item, locale: "de") == .correct)
    }

    @Test func umlautSpellingMatches() {
        let item = TestSupport.word("w.a", "가", "Mütter")
        #expect(GermanAnswerChecker.check("Muetter", item: item, locale: "de") == .correct)
    }

    @Test func primaryIsAcceptedEvenWhenNotListed() {
        let item = TestSupport.word("w.a", "가", "Hund", accepted: ["Köter"])
        #expect(GermanAnswerChecker.check("Hund", item: item, locale: "de") == .correct)
        #expect(GermanAnswerChecker.check("Köter", item: item, locale: "de") == .correct)
    }

    @Test(arguments: ["ich", "Ich", "ich höflich", "ich hoeflich", "ich (höflich)", "Ich  Höflich!"])
    func politeIchVariants(_ input: String) throws {
        #expect(try check(input, "저") == .correct)
    }

    @Test(arguments: ["Reis", "Reis gekocht", "gekochter Reis", "Essen", "Mahlzeit"])
    func parentheticalAnswersAcceptBothVariants(_ input: String) throws {
        #expect(try check(input, "밥") == .correct)
    }

    @Test func singleWordEinMatchesAcceptedEin() throws {
        #expect(try check("ein", "하나") == .correct)
        #expect(try check("eins", "하나") == .correct)
        #expect(try check("eine", "하나") == .correct)
    }

    @Test func articleIsIgnoredInInput() throws {
        #expect(try check("das Wasser", "물") == .correct)
        #expect(try check("ein Wasser", "물") == .correct)
    }

    // MARK: user synonyms

    @Test func userSynonymIsAccepted() throws {
        #expect(try check("Nass", "물", synonyms: ["Nass"]) == .correct)
        #expect(try check("nass", "물") == .wrong)
    }

    @Test func userSynonymsAreExpandedToo() throws {
        #expect(try check("Flüssigkeit", "물", synonyms: ["Flüssigkeit (kalt)"]) == .correct)
        #expect(try check("Flüssigkeit kalt", "물", synonyms: ["Flüssigkeit (kalt)"]) == .correct)
    }

    @Test func userSynonymTakesPartInTypoTolerance() throws {
        #expect(try check("Fluessigkei", "물", synonyms: ["Flüssigkeit"]) == .correctWithTypo(matched: "Flüssigkeit"))
    }

    // MARK: rejected

    @Test func rejectedAnswerIsWrong() throws {
        #expect(try check("mich", "우유") == .wrong)
        #expect(try check("Mich", "우유") == .wrong)
        #expect(try check("  mich! ", "우유") == .wrong)
    }

    @Test func rejectedBeatsUserSynonym() throws {
        #expect(try check("mich", "우유", synonyms: ["mich"]) == .wrong)
    }

    @Test func rejectedIsComparedAfterNormalization() {
        let item = TestSupport.word("w.a", "가", "Fuß", rejected: ["der Füße"])
        #expect(GermanAnswerChecker.check("fuesse", item: item, locale: "de") == .wrong)
    }

    @Test func rejectedBeatsWrongScriptCheck() {
        let item = TestSupport.word("w.a", "가", "Milch", rejected: ["물"])
        #expect(GermanAnswerChecker.check("물", item: item, locale: "de") == .wrong)
    }

    @Test func rejectedWordDoesNotBlockUnrelatedTypos() throws {
        #expect(try check("Milc", "우유") == .correctWithTypo(matched: "Milch"))
    }

    // MARK: typos

    @Test func missingLetterIsTypoCorrect() throws {
        #expect(try check("Milc", "우유") == .correctWithTypo(matched: "Milch"))
        #expect(try check("Wassr", "물") == .correctWithTypo(matched: "Wasser"))
    }

    @Test func typoMatchReportsReadableVariant() throws {
        #expect(try check("Reiss", "밥") == .correctWithTypo(matched: "Reis"))
        #expect(try check("Reis gekoch", "밥") == .correctWithTypo(matched: "Reis gekocht"))
    }

    @Test func tooFarAwayIsWrong() throws {
        #expect(try check("Was", "물") == .wrong)
        #expect(try check("Wsr", "물") == .wrong)
    }

    @Test func answersOfThreeCharactersAllowNoTypo() {
        let item = TestSupport.word("w.a", "가", "Tag")
        #expect(GermanAnswerChecker.check("Tag", item: item, locale: "de") == .correct)
        #expect(GermanAnswerChecker.check("Tab", item: item, locale: "de") == .wrong)
        #expect(GermanAnswerChecker.check("Ta", item: item, locale: "de") == .wrong)
    }

    @Test func toleranceUsesLengthOfNormalizedAnswerBands() {
        let medium = TestSupport.word("w.a", "가", "Schule")  // 6 characters: one typo
        #expect(GermanAnswerChecker.check("Schul", item: medium, locale: "de") == .correctWithTypo(matched: "Schule"))
        #expect(GermanAnswerChecker.check("Schu", item: medium, locale: "de") == .wrong)

        let long = TestSupport.word("w.b", "나", "Kühlschrank")  // normalized: kuehlschrank (12)
        #expect(GermanAnswerChecker.check("Kuehlschrnk", item: long, locale: "de") == .correctWithTypo(matched: "Kühlschrank"))
        #expect(GermanAnswerChecker.check("Kuehlschrk", item: long, locale: "de") == .correctWithTypo(matched: "Kühlschrank"))
        #expect(GermanAnswerChecker.check("Kuehlschr", item: long, locale: "de") == .wrong)
    }

    @Test func sevenCharactersAllowTwoTypos() {
        let item = TestSupport.word("w.a", "가", "Freunde")  // 7
        #expect(GermanAnswerChecker.check("Freun", item: item, locale: "de") == .correctWithTypo(matched: "Freunde"))
        #expect(GermanAnswerChecker.check("Freu", item: item, locale: "de") == .wrong)
    }

    @Test func sixCharactersAllowOnlyOneTypo() {
        let item = TestSupport.word("w.a", "가", "Wasser")
        #expect(GermanAnswerChecker.check("Wasse", item: item, locale: "de") == .correctWithTypo(matched: "Wasser"))
        #expect(GermanAnswerChecker.check("Wass", item: item, locale: "de") == .wrong)
    }

    @Test func fourCharactersAllowOneTypo() {
        let item = TestSupport.word("w.a", "가", "Haus")
        #expect(GermanAnswerChecker.check("Hau", item: item, locale: "de") == .correctWithTypo(matched: "Haus"))
        #expect(GermanAnswerChecker.check("Ha", item: item, locale: "de") == .wrong)
    }

    @Test func closestTypoMatchWins() {
        let item = TestSupport.word("w.a", "가", "Hausen", accepted: ["Hausen", "Haustier", "Hauser"])
        // "Hauser" is an exact accepted answer: no typo involved.
        #expect(GermanAnswerChecker.check("Hauser", item: item, locale: "de") == .correct)
        // "Hausem": distance 1 to Hausen, 2 to Hauser would be 1 as well, tie goes to the first.
        #expect(GermanAnswerChecker.check("Hausem", item: item, locale: "de") == .correctWithTypo(matched: "Hausen"))
    }

    @Test func smallerDistanceBeatsEarlierOrder() {
        let item = TestSupport.word("w.a", "가", "Fahrzeug", accepted: ["Fahrzeug", "Fahrzeugs"])
        // distance 2 to the primary "fahrzeug"... and 1 to "fahrzeugs"
        #expect(GermanAnswerChecker.check("Fahrzeugsx", item: item, locale: "de") == .correctWithTypo(matched: "Fahrzeugs"))
    }

    @Test func tieGoesToPrimaryThenAcceptedThenSynonyms() {
        let item = TestSupport.word("w.a", "가", "Hunde", accepted: ["Hunde", "Hundt"])
        #expect(GermanAnswerChecker.check("Hundx", item: item, locale: "de", userSynonyms: ["Hundy"]) == .correctWithTypo(matched: "Hunde"))
        let accepted = TestSupport.word("w.b", "나", "Katze", accepted: ["Katzo"])
        #expect(GermanAnswerChecker.check("Katzx", item: accepted, locale: "de", userSynonyms: ["Katzy"]) == .correctWithTypo(matched: "Katze"))
        let listed = TestSupport.word("w.c", "다", "Zzzzzz", accepted: ["Katzo"])
        #expect(GermanAnswerChecker.check("Katzx", item: listed, locale: "de", userSynonyms: ["Katzy"]) == .correctWithTypo(matched: "Katzo"))
    }

    // MARK: wrong script and wrong answers

    @Test(arguments: ["물", "우유", "ㅁ", "Wasser 물"])
    func hangulInputIsWrongScript(_ input: String) throws {
        #expect(try check(input, "물") == .wrongScript)
    }

    @Test(arguments: ["Hund", "Brot", "Wasserglas", "123"])
    func otherAnswersAreWrong(_ input: String) throws {
        #expect(try check(input, "물") == .wrong)
    }

    @Test(arguments: ["", "   ", "!?", "\n"])
    func emptyInputIsWrong(_ input: String) throws {
        #expect(try check(input, "물") == .wrong)
    }

    @Test func articleAloneIsNotAMatchForAnotherAnswer() throws {
        #expect(try check("der", "물") == .wrong)
    }

    @Test func wrongAfterStrippingOnlyArticle() throws {
        #expect(try check("das Brot", "물") == .wrong)
    }
}

private func levelOneItems() throws -> [ContentItem] {
    let url = ContentLoader.bundledBaseURL.appendingPathComponent("levels/level-01.json")
    return try JSONDecoder().decode(Level.self, from: Data(contentsOf: url)).items
}

private func levelOneItem(_ korean: String) throws -> ContentItem {
    try #require(try levelOneItems().first { $0.korean == korean })
}
