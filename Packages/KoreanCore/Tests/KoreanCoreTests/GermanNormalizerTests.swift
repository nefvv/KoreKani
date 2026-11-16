import Testing
import Foundation
@testable import KoreanCore

@Suite struct GermanNormalizerTests {
    @Test(arguments: [
        ("Wasser", "wasser"),
        ("Müde", "muede"),
        ("Ärger", "aerger"),
        ("Öl", "oel"),
        ("Straße", "strasse"),
        ("Danke schön", "danke schoen"),
        ("GRÜSSE", "gruesse"),
        ("Äpfel und Ölküchen", "aepfel und oelkuechen"),
    ])
    func umlautsAndEszett(_ input: String, _ expected: String) {
        #expect(GermanNormalizer.normalize(input) == expected)
    }

    @Test func decomposedUmlautEqualsComposed() {
        #expect(GermanNormalizer.normalize("scho\u{0308}n") == GermanNormalizer.normalize("schön"))
        #expect(GermanNormalizer.normalize("scho\u{0308}n") == "schoen")
    }

    @Test(arguments: [
        ("der Hund", "hund"),
        ("Die Frau", "frau"),
        ("das Haus", "haus"),
        ("den Tisch", "tisch"),
        ("dem Mann", "mann"),
        ("des Tages", "tages"),
        ("ein Buch", "buch"),
        ("eine Katze", "katze"),
        ("einen Hund", "hund"),
        ("einem Kind", "kind"),
        ("einer Frau", "frau"),
        ("zu Hause", "hause"),
        ("zu spät", "spaet"),
    ])
    func leadingArticleOrZuIsStripped(_ input: String, _ expected: String) {
        #expect(GermanNormalizer.normalize(input) == expected)
    }

    @Test(arguments: ["ein", "eine", "der", "die", "das", "zu", "Ein", "ein.", " der "])
    func singleArticleWordStays(_ input: String) {
        let expected = input.trimmingCharacters(in: .whitespaces).lowercased().replacingOccurrences(of: ".", with: "")
        #expect(GermanNormalizer.normalize(input) == expected)
    }

    @Test func onlyOneArticleIsStripped() {
        #expect(GermanNormalizer.normalize("der die Frau") == "die frau")
        #expect(GermanNormalizer.normalize("ein ein") == "ein")
    }

    @Test func articleInsideOrAtTheEndStays() {
        #expect(GermanNormalizer.normalize("Mutter der Kinder") == "mutter der kinder")
        #expect(GermanNormalizer.normalize("Haus zu") == "haus zu")
    }

    @Test func wordsMerelyStartingWithAnArticleStay() {
        #expect(GermanNormalizer.normalize("einfach gut") == "einfach gut")
        #expect(GermanNormalizer.normalize("Zug") == "zug")
        #expect(GermanNormalizer.normalize("dasselbe Haus") == "dasselbe haus")
    }

    @Test(arguments: [
        ("  Hallo  ", "hallo"),
        ("Guten   Tag", "guten tag"),
        ("\tGuten\nTag ", "guten tag"),
        ("", ""),
        ("   ", ""),
    ])
    func whitespace(_ input: String, _ expected: String) {
        #expect(GermanNormalizer.normalize(input) == expected)
    }

    @Test(arguments: [
        ("Hallo!", "hallo"),
        ("Wasser?", "wasser"),
        ("Hallo, Welt.", "hallo welt"),
        ("\"Ja\"", "ja"),
        ("'nein'", "nein"),
        ("a; b: c", "a b c"),
        ("ich (höflich)", "ich hoeflich"),
        ("!?.,;:\"'()", ""),
    ])
    func punctuation(_ input: String, _ expected: String) {
        #expect(GermanNormalizer.normalize(input) == expected)
    }

    @Test func removingPunctuationLeavesNoGaps() {
        #expect(GermanNormalizer.normalize("a , b") == "a b")
        #expect(GermanNormalizer.normalize("a ! b") == "a b")
        #expect(GermanNormalizer.normalize(" . der Hund ") == "hund")
    }

    @Test func otherPunctuationStays() {
        #expect(GermanNormalizer.normalize("Hin-und-her") == "hin-und-her")
    }

    @Test func normalizeIsIdempotent() {
        for text in ["Die Straße!", "ein Müll", "ich (höflich)", "zu Hause"] {
            let once = GermanNormalizer.normalize(text)
            #expect(GermanNormalizer.normalize(once) == once)
        }
    }

    // MARK: expand

    @Test(arguments: [
        ("ich (höflich)", ["ich", "ich höflich"]),
        ("Reis (gekocht)", ["Reis", "Reis gekocht"]),
        ("(sich) freuen", ["freuen", "sich freuen"]),
        ("ein (kleines) Haus", ["ein Haus", "ein kleines Haus"]),
        ("Haus", ["Haus"]),
        ("  Haus  ", ["Haus"]),
        ("a (b) c (d)", ["a c", "a b c d"]),
        ("ich ()", ["ich"]),
        ("(nur)", ["nur"]),
    ])
    func expand(_ input: String, _ expected: [String]) {
        #expect(GermanNormalizer.expand(input) == expected)
    }

    @Test(arguments: ["ich (höflich", "ich höflich)", ")ich(", "((a)"])
    func unbalancedParenthesesMeanNoParentheticalPart(_ input: String) {
        #expect(GermanNormalizer.expand(input) == [input])
    }

    @Test func expandOfEmptyAnswerIsEmpty() {
        #expect(GermanNormalizer.expand("").isEmpty)
        #expect(GermanNormalizer.expand("   ").isEmpty)
    }

    // MARK: keys

    @Test func keysExpandThenNormalize() {
        #expect(GermanNormalizer.keys(forAnswer: "ich (höflich)") == ["ich", "ich hoeflich"])
        #expect(GermanNormalizer.keys(forAnswer: "Reis (gekocht)") == ["reis", "reis gekocht"])
        #expect(GermanNormalizer.keys(forAnswer: "der Straße") == ["strasse"])
    }

    @Test func keysLeaveOutEmptyResults() {
        #expect(GermanNormalizer.keys(forAnswer: "").isEmpty)
        #expect(GermanNormalizer.keys(forAnswer: "(...)").isEmpty)
        #expect(GermanNormalizer.keys(forAnswer: "?!").isEmpty)
    }

    // MARK: meaning keys

    @Test func meaningKeysCoverPrimaryAndAccepted() {
        let item = TestSupport.word("w.a", "가", "Reis (gekocht)", accepted: ["gekochter Reis", "Essen"])
        #expect(GermanNormalizer.meaningKeys(item, locale: "de") == ["reis", "reis gekocht", "gekochter reis", "essen"])
    }

    @Test func meaningKeysIncludePrimaryEvenWhenNotListedAsAccepted() {
        let item = TestSupport.word("w.a", "가", "Milch", accepted: ["Kuh milch"])
        #expect(GermanNormalizer.meaningKeys(item, locale: "de") == ["milch", "kuh milch"])
    }

    @Test func meaningKeysIgnoreRejected() {
        let item = TestSupport.word("w.a", "가", "Milch", rejected: ["mich"])
        #expect(!GermanNormalizer.meaningKeys(item, locale: "de").contains("mich"))
    }

    @Test func meaningKeysOfBundledPronouns() throws {
        let ich = try levelOneItem("저")
        let informalIch = try levelOneItem("나")
        #expect(GermanNormalizer.meaningKeys(ich, locale: "de") == ["ich", "ich hoeflich"])
        #expect(GermanNormalizer.meaningKeys(informalIch, locale: "de") == ["ich", "ich informell"])
    }

    @Test func pronounsOverlapOnIch() throws {
        let formal = try levelOneItem("저")
        let informal = try levelOneItem("나")
        #expect(GermanNormalizer.meaningsOverlap(formal, informal, locale: "de"))
        #expect(GermanNormalizer.meaningsOverlap(informal, formal, locale: "de"))
    }

    @Test func waterAndMilkDoNotOverlap() throws {
        let water = try levelOneItem("물")
        let milk = try levelOneItem("우유")
        #expect(!GermanNormalizer.meaningsOverlap(water, milk, locale: "de"))
    }

    @Test func itemOverlapsItself() throws {
        let water = try levelOneItem("물")
        #expect(GermanNormalizer.meaningsOverlap(water, water, locale: "de"))
    }

    @Test func overlapNeedsExpansion() {
        let a = TestSupport.word("w.a", "가", "ich (a)")
        let b = TestSupport.word("w.b", "나", "ich (b)")
        #expect(GermanNormalizer.meaningsOverlap(a, b, locale: "de"))
    }

    @Test func articleDifferencesDoNotPreventOverlap() {
        let a = TestSupport.word("w.a", "가", "das Haus")
        let b = TestSupport.word("w.b", "나", "Haus")
        #expect(GermanNormalizer.meaningsOverlap(a, b, locale: "de"))
    }
}

private func levelOneItems() throws -> [ContentItem] {
    let url = ContentLoader.bundledBaseURL.appendingPathComponent("levels/level-01.json")
    return try JSONDecoder().decode(Level.self, from: Data(contentsOf: url)).items
}

private func levelOneItem(_ korean: String) throws -> ContentItem {
    try #require(try levelOneItems().first { $0.korean == korean })
}
