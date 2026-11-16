import Testing
@testable import KoreanCore

@Suite struct LevenshteinTests {
    @Test(arguments: [
        ("", "", 0),
        ("abc", "abc", 0),
        ("", "abc", 3),
        ("abc", "", 3),
        ("milc", "milch", 1),
        ("wassr", "wasser", 1),
        ("was", "wasser", 3),
        ("kitten", "sitting", 3),
        ("abc", "abd", 1),
        ("ab", "ba", 2),
        ("물", "불", 1),
        ("안녕", "안녕하세요", 3),
    ])
    func distance(_ a: String, _ b: String, _ expected: Int) {
        #expect(Levenshtein.distance(a, b) == expected)
    }

    @Test(arguments: [("milc", "milch"), ("", "xyz"), ("kitten", "sitting")])
    func distanceIsSymmetric(_ a: String, _ b: String) {
        #expect(Levenshtein.distance(a, b) == Levenshtein.distance(b, a))
    }

    @Test func distanceCountsCharactersNotScalars() {
        #expect(Levenshtein.distance("a\u{0308}", "ä") == 0)
        #expect(Levenshtein.distance("ä", "a") == 1)
    }
}
